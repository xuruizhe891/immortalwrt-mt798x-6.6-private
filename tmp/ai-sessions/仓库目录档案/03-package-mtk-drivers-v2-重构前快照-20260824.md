# 仓库目录档案 03-v2：package/mtk/drivers/ 的 mt_wifi7 与 mt_hwifi 两棵树

## 1. 文件头

**性质**：本册是 `package/mtk/drivers/` 下 `mt_wifi7/` 与 `mt_hwifi/` 两个包的目录档案第二版（v2）。交付目标：两棵树各自的完整独立登记——包层、`files/`、`patches/`、`src/` 全部五个块（bin、mt_wifi、mt_wifi_ap、warp_driver、wlan_hwifi）逐层展开，每个目录一行、每个文件一条（名称＋字节数＋mtime）；外加双树对照专节。读者是不带任何上下文的人：看完本册知道两棵树各由什么组成、任何目录任何文件在哪里、两棵树是什么关系；从任何一节读起，不翻回开头也能说清当前对象在树中的位置。

**为什么有 v2**：同库既有 `tmp/ai-sessions/仓库目录档案/03-package-mtk-drivers.md`（v1，2863 行）覆盖了 drivers 五个包，其清单本体经抽样实测可靠，但它有两类实证缺陷：其一，部分段标题括注的汇总数字与段内清单不一致（全书累计四例同型错误，均源于手工汇总）；其二，v1 中 mt_hwifi 侧的 bin、wlan_hwifi、mt_wifi_ap、mt_wifi 四块以 diff 对照结论代替独立清单，导致 mt_hwifi 这棵树在 v1 里实际不存在。v2 只做这两包、把两棵树都写成独立的全量登记，修正上述两类缺陷。v1 对 drivers 下其余三个包（warp 独立包、wifi-profile、mt_wifi_cmn）已做透，本册不重复——需要这三个包的读者直接查 v1 第 3、4 节（v1 位于 tmp/ 下，非永久保留物，此指引仅作线索）。另有一份中断的半途产物 `tmp/ai-sessions/20260824-03-mt_wifi块重测稿.md`，与本册无关，本册未采用其任何内容。

**背景事实（编译配置现状，只登记不展开）**：本 SDK 从上游拿来后编译配置未调整，mt_wifi7 与 mt_hwifi 两棵树都会被编译（混合编译状态）。因此两棵树同等重要，不存在"一棵是基准、另一棵是对照"的关系——本册对两棵树做完全对称的独立登记。

**基准时点**：2026 年 08 月 24 日，当次 date 实测输出：`2026年 08月 24日 星期一 16:10:52 CST`。文中全部 mtime 为截至该时点的快照值。已知噪音声明：本仓 mtime 含大量用户侧回滚痕迹，不是重要性的信号——本册照登 mtime 但不围绕它做任何重点凸出；ls 输出对六个月内的 mtime 省略年份，本册按原样登记（如 `6月 28 23:01`，年份即基准年 2026）。

**范围声明**：

- 做：`package/mtk/drivers/mt_wifi7/` 与 `package/mtk/drivers/mt_hwifi/` 两包全部——包层、`files/`、`patches/`、`src/` 五块，目录与文件全量登记（名称＋字节数＋mtime）。
- 做：双树对照——`diff -rq` 整体与分块结果、差异文件的块级分解。
- 做：隐藏文件核查——清单主口径用 `ls -la`（含点开头文件），不遗漏隐藏条目。
- 不做：drivers 下其余三包（warp 独立包、wifi-profile、mt_wifi_cmn——见 v1）；不读任何文件正文；不做 rz 标记扫描；不做编译面分析。

**口径声明**：

- 测绘方式：逐层 `ls -la <路径> | cat -n` 全量输出，一层看完再进下一层；规模统计用 `find <路径> -type d | wc -l` 与 `find <路径> -type f | wc -l` 纯计数；镜像对照用 `diff -rq <路径A> <路径B>` 全量输出。
- 计数纪律：一切汇总数字由工具得出（cat -n 序号或 wc -l），禁止人工逐行点数；每个目录的对账公式：`ls -la` 条目数（去 `.` 与 `..` 与"总计"行）＝ `find <目录> -mindepth 1 -maxdepth 1` 条目数。
- 目录节点：名称一行；目录自身的字节数无意义，不登记；目录条目的 mtime 照登。
- 文件条目：名称＋字节数＋mtime，从当次 ls -la 输出逐字复制；可执行位（rwx 开头）就地注明。
- 负结论（"不存在/没有"类）：换至少一条路径再验一次后才允许写下。

**深度分档声明**：本册无骨架档、无未深入档——两包范围内全部目录进入本体全量档（名称＋字节数＋mtime 全登记）。唯一例外形态：双树中完全相同的部分，两侧仍各自独立登记（不省略任何一侧的清单）；对照结论集中在第 5 章，不替代任何一侧的清单。

## 2. 总览与双树关系

### 2.1 对象位置与规模总表

本册对象是 `package/mtk/drivers/` 下五个包中的两个。drivers 层第一层共五个成员（mt_wifi7、mt_hwifi、mt_wifi_cmn、warp、wifi-profile，均当次 ls 实测），其余三个包的登记见 v1（指引见文件头）。

规模总表（当次证据：各包 `find <包> -type d | wc -l` 与 `find <包> -type f | wc -l`，2026-08-24）：

| 包 | 目录数（含自身） | 文件数 |
|---|---|---|
| mt_wifi7 | 182 | 1379 |
| mt_hwifi | 192 | 1412 |

计数核对（分块求和，全部来自 find 当次输出）：mt_wifi7 的 182＝包层自身 1＋files 1＋patches 1＋src 1＋src 五块目录和 178（bin 9＋mt_wifi 136＋mt_wifi_ap 1＋warp_driver 15＋wlan_hwifi 17，各含块自身）；其 1379＝src 五块文件和 1364（107＋984＋1＋113＋159）＋files 8＋patches 3＋包层直接文件 4。mt_hwifi 的分解见第 4 章各节，两树的 src 五块目录数与文件数逐项相等。

### 2.2 双树关系：src 结构同构，内容差异 18 个文件

当次证据一（整体）：`diff -rq mt_wifi7/src mt_hwifi/src` 输出恰 18 行"文件……不同"、零行"Only in"（2026-08-24）。零 Only in 即两侧的目录集合与文件集合完全一致——src 结构同构成立。

当次证据二（分块复核，排除整体输出截断可能）：对五个块逐一 `diff -rq`：

| 块 | 差异文件数 |
|---|---|
| src/bin/ | 0 |
| src/mt_wifi/ | 5 |
| src/mt_wifi_ap/ | 1 |
| src/warp_driver/ | 12 |
| src/wlan_hwifi/ | 0 |

分块和 0＋5＋1＋12＋0＝18，与整体输出的 18 行一致；差异文件的逐条路径清单见第 5 章。结论：两树 src 同构，内容差异集中于三个块；bin 与 wlan_hwifi 两块内容完全相同。包层与 files/、patches/ 两树各自独立存在（不在同一相对路径下可比对的部分，diff 不覆盖；其异同由读者对比第 3、4 两章的独立清单自行判断，本册不下内容结论）。

warp 驱动另有第三副本：drivers 层独立包 `package/mtk/drivers/warp/`。三副本两两存在内容差异的现象已在 v1 第 4.4 节做透，本册不重复；本册只登记两树内嵌副本各自的清单（3.8 节与 4.8 节）。

### 2.3 阅读导航说明

本册按"一章一树"组织：第 3 章登记 mt_wifi7，第 4 章登记 mt_hwifi，两章内部结构对称（x.1 包层、x.2 files、x.3 patches、x.4 src 第一层、x.5 至 x.9 依次为 src 下五个块，块序按字母序 bin、mt_wifi、mt_wifi_ap、warp_driver、wlan_hwifi）。每一节标题自带该节对象在包内的完整路径；每一节首行给出当次证据命令；每一节内的清单是该目录的全部直接成员（子目录条目尾注指向其展开小节编号，文件条目带字节数与 mtime，不再重复展开）。任何时刻想知道当前读到的目录属于哪棵树、哪个块：看所在节标题即可，第 6 章的全目录总图提供从树根到任一目录的反查索引。

## 3. mt_wifi7 包全量

本章登记 `package/mtk/drivers/mt_wifi7/` 整棵树。除特别注明外，所有路径省略共同前缀 `package/mtk/drivers/mt_wifi7/`；所有证据命令于 2026-08-24 执行。

### 3.1 包层

当次证据：`ls -la package/mtk/drivers/mt_wifi7 | cat -n`：条目 7 个（cat -n 第 4 至 10 行），其中文件 4、目录 3；无隐藏条目（ls -la 口径）。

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

当次证据：`ls -la package/mtk/drivers/mt_wifi7/files | cat -n`：条目 8 个，全部为文件，无子目录、无隐藏条目。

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

当次证据：`ls -la package/mtk/drivers/mt_wifi7/patches | cat -n`：条目 3 个，全部为文件，无子目录、无隐藏条目。

```
970-fix-linux-6.6-fortify-warnings.patch   文件 27512 字节 mtime 6月 28 23:01
971-fix-gpl-symbol-ktime-get.patch         文件 7505 字节 mtime 6月 28 23:01
972-fix-PeerProbeReqSanity.patch           文件 2018 字节 mtime 6月 28 23:01
```

### 3.4 src/ 第一层

当次证据：`ls -la package/mtk/drivers/mt_wifi7/src | cat -n`：条目 5 个，全部为目录，无直接文件、无隐藏条目。

```
bin/            目录 mtime 6月 28 23:01 → 见 3.5 节
mt_wifi/        目录 mtime 6月 28 23:01 → 见 3.6 节
mt_wifi_ap/     目录 mtime 7月 1 15:16 → 见 3.7 节
warp_driver/    目录 mtime 6月 28 23:01 → 见 3.8 节
wlan_hwifi/     目录 mtime 6月 28 23:01 → 见 3.9 节
```

### 3.5 src/bin/

块规模（find 当次实测）：子目录 8 个（不含块自身）、文件 107 个。以下按目录逐个登记，共 9 个节点（含块自身）。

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

当次证据：`ls -la …/src/bin/mt7992/rebb | cat -n`：条目 68 个＝目录 1＋文件 67（find 复核第一层文件：67）。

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

bin 块对账：六层文件清单条目 4＋16＋5＋3＋67＋12＝107，与块 find 计数 107 一致；目录节点 9（块自身＋八个子目录），与块 find 目录计数 9 一致。

### 3.6 src/mt_wifi/

块规模（find 当次实测）：子目录 135 个（不含块自身）、文件 984 个，是 src 五块中最大的一块。以下按一级子目录分小节登记，共 18 个一级子目录；每个小节内按目录逐个列出直接成员清单。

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

ate 子树对账：文件 1＋8＋3＋1＋2＋3＋2＋2＋1＋2＋2＝27，与 find 计数 27 一致。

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

`chip/mcu/`：10 文件——andes_core.c 29216、andes_mt.c 190507、cmm_fw_uni_cmd.c 1174789、cmm_fw_uni_event.c 306381（mtime 8月 5 01:03）、fw_cmd.c 190935、mcu.c 1502、mt_cmd.c 572819、mt_fdb.c 22645（mtime 8月 5 01:03）、rules.mk 334、wifi_md_coex.c 5442（其余 mtime 全部 6月 28 23:01）。注：cmm_fw_uni_event.c 与 mt_fdb.c 是双树差异文件之一（第 5 章）。

`chip/mt7990/`：4 文件——mt7990.c 438220、mt7990_dbg.c 199762、mt7990_ser.c 16262、rules.mk 201（mtime 全部 6月 28 23:01）。

`chip/mt7992/`：4 文件——mt7992.c 469537（mtime 8月 6 04:52）、mt7992_dbg.c 209052、mt7992_ser.c 16256、rules.mk 201（其余 mtime 全部 6月 28 23:01）。注：mt7992.c 是双树差异文件之一。

chip 子树对账：文件 2＋3＋10＋4＋4＝23，与 find 计数 23 一致。

#### 3.6.5 src/mt_wifi/common/

当次证据：`ls -la …/src/mt_wifi/common | cat -n`：条目 70 个＝文件 64（find 复核第一层文件：64）＋目录 6。

本层 64 个文件（名称＋字节数，mtime 除注明外全部 6月 28 23:01）：a4_conn.c 28905、action.c 63826、afc.c 138404、ba_action.c 112501、bcn.c 137585、bgnd_scan.c 84416、capi.c 80360（mtime 8月 5 01:00）、client_wds.c 5777、cmm_cfg.c 401525、cmm_cmd.c 29597、cmm_data.c 224598、cmm_info.c 706508、cmm_info_element.c 46602、cmm_mat.c 11437、cmm_mat_iparp.c 21804、cmm_mat_ipv6.c 24172、cmm_mat_pppoe.c 28030、cmm_radar.c 58294、cmm_rdm_mt.c 301570、cmm_rvr_dbg.c 38749、cmm_sanity.c 79652、cmm_sync.c 55738、cmm_tcprack.c 40499、config_phy.c 8330、dabs_qos.c 53867、dbg_ctrl.c 26610、dump.c 10783、fd.c 5127、fpga.c 459、fp_qm.c 43400、he_cfg.c 54753、log_time.c 4119、misc_app.c 5069、mld_link_mgr.c 117327、mlme.c 196522、multi_channel.c 0、multi_hif.c 4260、nfc.c 788、op_class.c 118354、qm.c 58951、qos.c 57389、routing_tab.c 15573、rt_channel.c 152471、rt_led.c 27818、rtmp_init.c 64487、rtmp_init_inf.c 39339、rtmp_timer.c 10504、rt_os_util.c 7448、rules.mk 1769、safe_chn.c 42154、scan.c 60946、scan_util.c 11095、scs.c 3073、sniffer_prism.c 7060、sniffer_radiotap.c 54762、spectrum.c 81503、sys_log.c 11131、tmr.c 7751、token.c 19958、txs.c 13116、vendor.c 30973、wdev.c 39097、wifi_sys_info.c 60340、wifi_sys_notify.c 2327。

本层 6 个目录及其内部：

- `bss_mngr/`：5 文件 bss_mngr.c 217430、bss_mngr_element.c 76848、bss_mngr_main.c 69765、bss_mngr_sec.c 12272、rules.mk 200（mtime 全部 6月 28 23:01）。
- `dbg_txcmd/`：3 文件 dbg_txcmd.c 15161、dbg_txcmd_framework.c 5876、rules.mk 152＋1 目录 include；`include/`：3 文件 dbg_txcmd.h 5996、dbg_txcmd_export.h 1001、dbg_txcmd_framework.h 3481。
- `fsm/`：13 文件 ap_mgmt_assoc.c 169696、ap_mgmt_auth.c 57484、ap_mgmt_cntl.c 3163、ap_mgmt_sync.c 44134、fsm_assoc.c 102171、fsm_auth.c 25678、fsm_cntl.c 20750、fsm_sync.c 98431、rules.mk 529、sta_mgmt_assoc.c 115206、sta_mgmt_auth.c 35019、sta_mgmt_cntl.c 143224、sta_mgmt_sync.c 71120。
- `mgmt/`：5 文件 be_phy.c 27223、mgmt_dev.c 3023、mgmt_entrytb.c 136045、mgmt_hw.c 893、rules.mk 180。
- `performance/`：2 文件 cmm_peak_adjust.c 18174、rules.mk 117。
- `security/`：15 文件 cmm_aes.c 32869、cmm_sec.c 66926、cmm_tkip.c 24829、cmm_wep.c 10305、cmm_wpa.c 248974、crypt_aes.c 76184、crypt_arc4.c 4405、crypt_biginteger.c 100652、crypt_bignum.c 16378、crypt_dh.c 7426、crypt_hmac.c 23486、crypt_md5.c 11337、crypt_sha2.c 31403、mlo_sec.c 5809、rules.mk 822＋2 目录 pmf、wpa3；`pmf/`：2 文件 pmf.c 81241、rules.mk 134；`wpa3/`：5 文件 bn_lib.c 139674、ecc.c 43692、owe.c 16101、rules.mk 262、sae.c 151108。

common 子树对账：文件 64＋5＋6＋13＋5＋2＋22＝117，与 find 计数 117 一致。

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

dvt 子树对账：文件 12＋8＝20，与 find 计数 20 一致。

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

feature 子树对账：文件合计 64（逐目录和与 find 计数一致），目录 22。

#### 3.6.9 src/mt_wifi/hif/

当次证据：`ls -la …/src/mt_wifi/hif | cat -n`：条目 4 个，均为文件，无子目录。

```
cmm_mac_pci.c   文件 1954 字节 mtime 6月 28 23:01
hif_pci.c       文件 6288 字节 mtime 6月 28 23:01
mt_io.c         文件 6976 字节 mtime 6月 28 23:01
rules.mk        文件 117 字节 mtime 6月 28 23:01
```

#### 3.6.10 src/mt_wifi/hw_ctrl/

当次证据：`ls -la …/src/mt_wifi/hw_ctrl | cat -n`：条目 28 个＝文件 25＋目录 3。

本层 25 个文件（名称＋字节数，mtime 除注明外全部 6月 28 23:01）：cmm_asic.c 116961、cmm_asic_mt_fmac.c 35544、cmm_asic_mt_fw.c 65702、cmm_chip.c 20645、cmm_chip_mt.c 19389、coex.c 869、ee_efuse.c 37117（mtime 7月 2 22:38）、ee_flash.c 19016、ee_i2cprom.c 4031、ee_prom.c 5300、eeprom.c 61897、greenap.c 22427、hdev_ctrl.c 57333、hw_ctrl_basic.c 22442、hw_ctrl.c 74237、hw_ctrl_cmd.c 42291、hw_ctrl_ops_v1.c 7277、hw_ctrl_ops_v2.c 9622、hwifi_main.c 72299、hw_init.c 4130、physical_device.c 40389、physical_device_thread.c 15099、physical_device_workq.c 12466、pp_cmd.c 22276、rules.mk 842、sr_cmd.c 414794。

本层 3 个目录及其内部：

- `hdev/`：4 文件 hdev_basic.c 2832、radio_ctrl.c 4451、rules.mk 171、wmm_ctrl.c 2821。
- `phy/`：3 文件 mt_phy.c 1784、phy.c 4409、rules.mk 483＋3 目录 phystate、rate_ctrl、txpwr。`phystate/`：1 文件 phystate.c 37381。`rate_ctrl/`：4 文件 ra_cfg.c 55056、ra_ctrl_mt.c 28248、ra_ctrl_mt_drv.c 30010、ra_wrapper_embedded.c 41676。`txpwr/`：8 文件（dat2h 20912 与 data2h 18704 为可执行文件，dat2h.c 8330、data2h.c 10919、Makefile 88、single_sku.c 33272、txpwr.c 8414）＋1 目录 sku_tables；`sku_tables/`：12 文件 Backoff_01.dat 180647、Backoff_02.dat 181827、Backoff_03.dat 181456、Backoff_04.dat 180405、Backoff_21.dat 184188、Backoff_default.dat 184304、Sku_01.dat 163938、Sku_02.dat 162286、Sku_03.dat 163939、Sku_04.dat 156520、Sku_21.dat 163939、Sku_default.dat 157511。
- `ser_mngr/`：2 文件 rules.mk 101、ser_mngr.c 22993。

hw_ctrl 子树对账：文件＝第一层 25＋hdev 4＋phy 第一层 3＋phystate 1＋rate_ctrl 4＋txpwr 第一层 8＋sku_tables 12＋ser_mngr 2＝59，与 find 计数 59 一致；目录 7（find 复核），即 hdev、phy、phystate、rate_ctrl、txpwr、sku_tables、ser_mngr。

#### 3.6.11 src/mt_wifi/include/

当次证据：`ls -la …/src/mt_wifi/include | cat -n`：条目 115 个＝文件 102（find 复核第一层）＋目录 13。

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

include 子树对账：以 find 计数为准——文件 431、目录 45（均不含 include 自身）。分块 find 复核值：chip 123、common 39、feature 24、hw_ctrl 66；其余按清单加总与总数闭合。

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

mk 子树对账：文件 4＋6＋12＝22，与 find 计数 22 一致。

#### 3.6.14 src/mt_wifi/os/

当次证据：`ls -la …/src/mt_wifi/os | cat -n`：条目 1 个，为目录 linux（mtime 6月 28 23:01）。

`os/linux/`：`ls -la` 条目 30 个＝文件 28（find 复核第一层：28）＋目录 2（cfg80211、plug_in）。28 个文件：android_priv_cmd.c 2714、ap_ioctl.c 33646、config.mk 0（零字节空文件）、diag.c 53673、inf_ppa.c 1562、Makefile.6 1581、Makefile.clean 680、Makefile.mt_wifi_ap 6329、Makefile.mt_wifi_cmn 55、mt_data.c 39358、mt_fwdump.c 4451、mt_linux.c 10296、multi_main_dev.c 2263、pci_main_dev.c 18352、rbus_prop_dev.c 1012、rt_linux.c 102848、rt_main_dev.c 28332、rt_pci_rbus.c 4026、rt_proc.c 17875、rt_profile.c 24799、rt_rbus_pci_drv.c 3217、rt_rbus_pci_util.c 10893、rt_txrx_hook.c 1386、rules.mk 697、sta_ioctl.c 91620、tm.c 5320、trace.c 7918、wbsys_main_dev.c 737（mtime 全部 6月 28 23:01）。

`cfg80211/`：12 文件 cfg80211_ap.c 116250、cfg80211_apcli.c 25196、cfg80211.c 533511、cfg80211drv.c 118588、cfg80211_inf.c 22785、cfg80211_rx.c 37124、cfg80211_scan.c 12751、cfg80211_tx.c 48732、cfg80211_util.c 62045、cfg80211_vndr_ap.c 9551、cfg80211_vndr_ftm.c 37615、rules.mk 482。

`plug_in/`：1 文件 Makefile 519＋2 目录 warp_proxy、whnat。`warp_proxy/`：3 文件 Makefile 697、warp_proxy.c 17490、warp_proxy.h 2258＋1 目录 chips（10 文件 warp_wifi_mt7615.c 3720、warp_wifi_mt7615.h 2382、warp_wifi_mt7915.c 4258、warp_wifi_mt7915.h 4257、warp_wifi_mt7916.c 3979、warp_wifi_mt7916.h 4367、warp_wifi_mt7981.c 5152、warp_wifi_mt7981.h 1076、warp_wifi_mt7986.c 5191、warp_wifi_mt7986.h 1076）。`whnat/`：24 文件 Makefile 479、wdma.c 7823、wdma.h 7663、wed.c 28178、wed_def.h 25780、wed.h 6014、woe_basic.c 3011、woe_basic.h 4467、woe_client_jedi.c 772、woe_client_jedi.h 1552、woe.h 2541、woe_hif.c 3876、woe_hif.h 2770、woe_hw.c 42347、woe_hw.h 3281、woe_main.c 25104、woe_mt7615.h 3481、woe_mt7915.h 4977、woe_mt7916.h 4833、woe_mt7981.h 4809、woe_mt7986.h 4809、woe_proc.c 19665、woe_ser.c 9717、woe_wifi.h 2332。

os 子树对账：文件 28＋12＋1＋3＋10＋24＝78，与 find 计数 78 一致；目录 6（find 复核：linux、cfg80211、plug_in、warp_proxy、chips、whnat）。

#### 3.6.15 src/mt_wifi/profiles/

当次证据：`ls -la …/src/mt_wifi/profiles | cat -n`：条目 7 个＝文件 5＋目录 2。

本层 5 个文件（mtime 全部 6月 28 23:01）：ap_profile.c 77051、cmm_profile.c 296362、rules.mk 189、sec_profile.c 81073、sta_profile.c 9810。

- `mt7990/`：24 文件 map_mt7990.dbdc.b0.dat 6494、map_mt7990.dbdc.b1.dat 6518、mt7990.11.dat 6179、mt7990.12.dat 6224、mt7990.13.dat 6240、mt7990.1.dat 272、mt7990.2.dat 250、mt7990.b1.5g.dat 6409、mt7990.b2.5g.dat 6425、mt7990.ccn34.1.dat 276、mt7990.ccn34.b0.dat 6371、mt7990.ccn34.b1.dat 6375、mt7990.ccn34.b2.dat 6517、mt7990.dbdc.b0.dat 2546、mt7990.dbdc.b1.dat 2542、mt7990-sku-bf.dat 1015、mt7990-sku.dat 8301、mt7990.slt.b0.dat 5949、mt7990.slt.b1.dat 5948、wifi_cert.1.dat 6442、wifi_cert.2.dat 6485、wifi_cert_eht.1.dat 6877、wifi_cert_eht.2.dat 6788、wifi_cert_eht.3.dat 6788。
- `mt7992/`：29 文件 map_mt7992.dbdc.b0.dat 6304、map_mt7992.dbdc.b1.dat 6328、mt7992.1_1.dat 202、mt7992.11.dat 5976、mt7992.1_2.dat 202、mt7992.12.dat 6021、mt7992.1_3.dat 202、mt7992.1.dat 196、mt7992.2.dat 188、mt7992.5040.b0.dat 6803、mt7992.5040.b1.dat 6726、mt7992.6000.1.dat 206、mt7992.6000.b0.dat 6793、mt7992.6000.b1.dat 6695、mt7992.6500.1.dat 206、mt7992.6500.b0.dat 6737、mt7992.6500.b1.dat 6645、mt7992.b0.2g.dat 6788、mt7992.b0.5g.dat 6714、mt7992.b1.5g.dat 6699、mt7992.b1.6g.dat 6799、mt7992.dbdc.b0.dat 2546、mt7992.dbdc.b1.dat 2542、mt7992-sku-bf.dat 944、mt7992-sku.dat 8237、mt7992.slt.b0.dat 5759、mt7992.slt.b1.dat 5758、wifi_cert.1.dat 6252、wifi_cert.2.dat 6295。

profiles 子树对账：文件 5＋24＋29＝58，与 find 计数 58 一致。

#### 3.6.16 src/mt_wifi/protocol/

当次证据：`ls -la …/src/mt_wifi/protocol | cat -n`：条目 9 个＝文件 5＋目录 4。

本层 5 个文件（mtime 全部 6月 28 23:01）：be_basic.c 6647、config_basic.c 8639、mgmt_phy.c 7521、protection.c 1682、rules.mk 184。

四个协议代际目录：`ac/`（4 文件 be_vht.c 3797、config_vht.c 4878、mgmt_vht.c 62902、rules.mk 163）、`ax/`（7 文件 bcolor_ctrl.c 4763、be_he.c 10174、bss_color.c 35413、bss_ops.c 56708、config_he.c 24106、mgmt_he.c 85711、rules.mk 269）、`be/`（4 文件 be_eht.c 2615、config_eht.c 23720、mgmt_eht.c 90748、rules.mk 167）、`leagcy/`（目录名原文如此，拼写即 leagcy；4 文件 be_ht.c 17623、config_ht.c 12855、mgmt_ht.c 49329、rules.mk 180）。

protocol 子树对账：文件 5＋4＋7＋4＋4＝24，与 find 计数 24 一致。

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

tools 子树对账：文件 4＋1＝5，与 find 计数 5 一致。

#### 3.6.19 src/mt_wifi/wlanif/

当次证据：`ls -la …/src/mt_wifi/wlanif | cat -n`：条目 2 个，均为文件，无子目录。

```
wlan_event.c    文件 4682 字节 mtime 6月 28 23:01
wlan_ioctl.c    文件 48238 字节 mtime 6月 28 23:01
```

mt_wifi 块总对账：一级子目录 18；文件合计（find 分块复核值）ap 19＋ate 27＋chip 23＋common 117＋doc 19＋dvt 20＋feature 64＋hif 4＋hw_ctrl 59＋include 431＋license 2＋mk 22＋os 78＋profiles 58＋protocol 24＋sta 10＋tools 5＋wlanif 2＝984，与块 find 计数 984 一致；子目录合计 135（ate 14＋chip 4＋common 9＋dvt 1＋feature 22＋hw_ctrl 7＋include 45＋mk 2＋os 6＋profiles 2＋protocol 4＋tools 1＋一级 18），与块 find 计数（136 含自身减自身）135 一致。

### 3.7 src/mt_wifi_ap/

当次证据：`ls -la …/src/mt_wifi_ap | cat -n`：条目 1 个，为文件，无子目录、无隐藏条目。

```
Makefile   文件 7130 字节 mtime 7月 1 15:16
```

注：此 Makefile 是双树差异文件之一（第 5 章）。

### 3.8 src/warp_driver/

块规模（find 当次实测）：子目录 14 个（不含块自身）、文件 113 个。本块是 warp 驱动的内嵌副本之一（三副本关系见第 5 章）。以下逐层登记。

`warp_driver/` 本层：条目 1 个，为目录 warp（mtime 6月 28 23:01）→ 全部内容在其下。

`warp_driver/warp/`：当次证据 `ls -la …/src/warp_driver/warp | cat -n`：条目 37 个＝文件 32（find 复核第一层：32）＋目录 5（bin、mcu、regs、tools、warp_platform）。

本层 32 个文件（名称＋字节数）：Makefile 4183（mtime 8月 5 00:31）、warp.h 4917、warp_bm.h 3393、warp_bus.c 3522、warp_bus.h 2177、warp_cfg.h 4736、warp_dbg.c 3334、warp_dbg.h 845、warp_hw.h 10234、warp_info.h 1102、warp_link_list.h 3424、warp_main.c 40390、warp_meminfo_list.h 10138、warp_muldf.c 898、warp_muldf.h 2401、warp_platform.h 1109、warp_proc.c 50115（mtime 8月 5 00:31）、warp_rx_bm.c 31287、warp_rx_page_bm.c 7546、warp_rx_tkid.c 2963、warp_rx_tkid.h 800、warp_ser.c 10969（mtime 8月 5 00:31）、warp_tx_bm.c 26484、warp_tx_bm_v2.c 6387、warp_utility.c 6487、warp_utility.h 6187、warp_wifi.c 2651、warp_wifi.h 6185、wdma.c 12236、wdma.h 2983、wed.c 52208（mtime 7月 1 17:26）、wed.h 10870（其余未注明者 mtime 全部 6月 28 23:01）。

各子目录：

- `bin/`：4 条目＝3 文件＋1 隐藏文件——7988_WOCPU0_RAM_CODE_release.bin 108952、7988_WOCPU1_RAM_CODE_release.bin 109144、7988_WOCPU2_RAM_CODE_release.bin 109144、`.dummy` 0 字节隐藏占位（mtime 全部 6月 28 23:01）。
- `mcu/`：16 文件 warp_ccif.c 4357（mtime 8月 5 00:51）、warp_ccif.h 969、warp_cmd.c 2544（mtime 8月 5 00:51）、warp_cmd.h 2705、warp_evt.c 7600（mtime 8月 5 00:51）、warp_evt.h 1486、warp_fwdl.c 15517（mtime 8月 5 00:51）、warp_fwdl.h 2481、warp_msg.c 20033（mtime 8月 5 00:51）、warp_msg.h 3176、warp_wo.c 22155（mtime 8月 5 00:51）、warp_wo.h 2448、warp_woctrl.c 13513 可执行（mtime 8月 5 00:51）、warp_woctrl.h 1021、warp_woif.c 884、warp_woif.h 6643（其余 mtime 全部 6月 28 23:01）。注：本目录中 warp_ccif.c、warp_cmd.c、warp_evt.c、warp_fwdl.c、warp_msg.c、warp_wo.c、warp_woctrl.c 七个 .c 文件是双树差异文件。
- `regs/`：6 目录 coda、reg_v1、reg_v2、reg_v3、reg_v3_1、reg_v3_2（mtime 除 reg_v2 为 8月 5 00:52 外全部 6月 28 23:01）。内部：
  - `coda/`：3 文件 wdma_hw.h 12230、wed_hw.h 92549、wox_ap2wo_mcu_ccif4.h 20010＋2 目录 reg_v2（2 文件 wox_mcu_cfg_hs.h 9640、wox_mcu_cfg_ls.h 56664）、reg_v2_3（2 文件 wox_mcu_cfg_hs.h 8056、wox_mcu_cfg_ls.h 58264）。
  - `reg_v1/`：6 文件 warp_hw_mtk.c 2705、warp_hw_mtk.h 870、warp_hw_v1.c 52754、warp_mt7622.c 2192、wdma_hw.h 5184、wed_hw.h 25692。
  - `reg_v2/`：6 文件 warp_hw_ccif.c 4412、warp_hw_v2.c 134463（mtime 8月 5 00:52）、warp_mt6890.c 10250、warp_mt6990.c 14253、warp_mt7981.c 11016、warp_mt7986.c 12206（mtime 8月 5 00:52）。注：warp_hw_v2.c 与 warp_mt7986.c 是双树差异文件。
  - `reg_v3/`：13 文件 coda.sh 3991 可执行、pao_hw.c 20736、pao_hw.h 381688、txbm_hw.c 10955、txbm_hw_v2.c 3495、warp_hw.c 190470、warp_hw_ccif.c 4452、warp_mt7988.c 10730、wdma_hw.h 112028、wed_hw.h 366505、wox_ap2wo_mcu_ccif4.h 23350、wox_mcu_cfg_hs.h 9401、wox_mcu_cfg_ls.h 73064。
  - `reg_v3_1/`：8 文件 coda.sh 2171 可执行、pao_hw.c 4873、pao_hw.h 50074、txbm_hw_v2.c 3359、warp_hw.c 139934、warp_mt7987.c 4518、wdma_hw.h 236562、wed_hw.h 791224。
  - `reg_v3_2/`：17 文件（find 复核：17）coda.sh 6606 可执行、pao_hw.c 6415、pao_hw.h 59062、pcie_mac.h 2214873、txbm_hw_v2.c 3502、warp_hw.c 127163、warp_hw_ccif.c 4375、warp_mt6988.c 13354、wdma_hw.h 269823、wdma_netsys3.c 24863、wdma_netsys6.c 11754、wdma_netsys.h 1578、wed_hw.h 1078856、wox_ap2wo_mcu_ccif4.h 18974、wox_mcu_cfg_hs.h 1859、wox_mcu_cfg_ls.h 47627、wox_mcu_cfg_on.h 17264。
- `tools/`：2 文件 bin2h 21296 可执行、bin2h.c 8028。
- `warp_platform/`：2 文件 warp_mtk.c 5818、warp_mtk.h 1495。

warp_driver 块对账：文件＝warp 第一层 32＋bin 4（含隐藏 .dummy）＋mcu 16＋regs 57（coda 3、coda/reg_v2 2、coda/reg_v2_3 2、reg_v1 6、reg_v2 6、reg_v3 13、reg_v3_1 8、reg_v3_2 17）＋tools 2＋warp_platform 2＝113，与块 find 计数 113 一致；子目录 14（bin、mcu、regs、tools、warp_platform 五个一级加 regs 内六个、coda 内两个），与块 find 目录计数（15 含自身减自身）14 一致。

### 3.9 src/wlan_hwifi/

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

wlan_hwifi 块对账：文件＝31＋10＋37＋2＋4＋4＋11＋12＋48＝159，与块 find 计数 159 一致；子目录 16（一级 8＋chips 内 2＋scripts 内 1＋tools 内 4＋colgin 内 1），与块 find 目录计数（17 含自身减自身）16 一致。

## 4. mt_hwifi 包全量

本章登记 `package/mtk/drivers/mt_hwifi/` 整棵树，章节结构与第 3 章对称。除特别注明外，所有路径省略共同前缀 `package/mtk/drivers/mt_hwifi/`；所有证据命令于 2026-08-24 执行。本章清单全部来自对 mt_hwifi 侧的当次独立实测，不引用第 3 章数据。

### 4.1 包层

当次证据：`ls -la package/mtk/drivers/mt_hwifi | cat -n`：条目 5 个＝文件 2＋目录 3；无隐藏条目。

```
config.in   文件 5105 字节 mtime 6月 28 23:01
files/      目录 mtime 6月 28 23:01 → 见 4.2 节
Makefile    文件 38590 字节 mtime 8月 5 00:31
patches/    目录 mtime 6月 28 23:01 → 见 4.3 节
src/        目录 mtime 8月 5 00:47 → 见 4.4 节
```

与 mt_wifi7 包层的差异：本包没有 `auto_build_kernel_5.x.sh` 与 `make-l1profile.py` 两个文件；`config.in` 与 `Makefile` 的字节数不同。

### 4.2 files/

当次证据：`ls -la package/mtk/drivers/mt_hwifi/files | cat -n`：条目 10 个，均为目录、无直接文件、无隐藏条目；命名形态为"型号-日期"：BE14000-20251226、BE14000-20260311、BE19000-20251226、BE19000-20260311、BE3600-20251226、BE3600-20260311、BE5040-20250423、BE5040-20251225、BE5040-20260310、BE7200-20260310（mtime 全部 6月 28 23:01）。各目录内容（均一层，无更深目录，mtime 全部 6月 28 23:01）：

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

files 子树对账：文件合计 45（find 复核一致），目录 10。

### 4.3 patches/

当次证据：`ls -la package/mtk/drivers/mt_hwifi/patches | cat -n`：条目 1 个，为文件，无子目录、无隐藏条目。

```
010-fix-fortify-mcu-wm-restart.patch   文件 429 字节 mtime 6月 28 23:01
```

### 4.4 src/ 第一层

当次证据：`ls -la package/mtk/drivers/mt_hwifi/src | cat -n`：条目 5 个，全部为目录，无直接文件、无隐藏条目。

```
bin/            目录 mtime 6月 28 23:01 → 见 4.5 节
mt_wifi/        目录 mtime 6月 28 23:01 → 见 4.6 节
mt_wifi_ap/     目录 mtime 6月 28 23:01 → 见 4.7 节
warp_driver/    目录 mtime 8月 5 00:47 → 见 4.8 节
wlan_hwifi/     目录 mtime 6月 28 23:01 → 见 4.9 节
```

### 4.5 src/bin/

块规模（find 当次实测）：子目录 8 个（不含块自身）、文件 107 个。以下按目录登记，共 9 个节点（含块自身）。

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

当次证据：`ls -la …/src/bin/mt7992/rebb | cat -n`：条目 68 个＝目录 1＋文件 67（find 复核第一层文件：67）。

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

bin 块对账：六层文件清单条目 4＋16＋5＋3＋67＋12＝107，与块 find 计数 107 一致；目录节点 9，与块 find 目录计数 9 一致。本块全部条目（名称、字节数、mtime）与第 3.5 节对应条目逐项相同，且 diff 判定两树该块内容完全相同（第 5 章）。

### 4.6 src/mt_wifi/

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

chip 子树对账：文件 2＋3＋10＋4＋4＝23，与 find 计数 23 一致；子目录 4。

#### 4.6.5 src/mt_wifi/common/

当次证据：`ls -la …/src/mt_wifi/common | cat -n`：条目 70 个＝文件 64（find 复核第一层：64）＋目录 6。本层 64 个文件的名称与 3.6.5 节清单完全相同，唯一字节数差异：**capi.c 79811**（双树差异文件，对侧 80360）；其余 63 个文件字节数逐项一致，mtime 全部 6月 28 23:01。六个子目录 bss_mngr、dbg_txcmd、fsm、mgmt、performance、security 当次实测结果：bss_mngr 5 文件（bss_mngr.c 217430、bss_mngr_element.c 76848、bss_mngr_main.c 69765、bss_mngr_sec.c 12272、rules.mk 200）、dbg_txcmd 3 文件＋include/ 3 文件（dbg_txcmd.h 5996、dbg_txcmd_export.h 1001、dbg_txcmd_framework.h 3481）、fsm 13 文件、mgmt 5 文件、performance 2 文件、security 15 文件＋pmf/ 2 文件＋wpa3/ 5 文件——以上各文件名称与字节数与 3.6.5 节逐项一致，mtime 全部 6月 28 23:01。

common 子树对账：文件 117（find 计数一致），子目录 9。

#### 4.6.6 src/mt_wifi/doc/

当次证据：`ls -la …/src/mt_wifi/doc | cat -n`：条目 19 个，均为文件（find 复核：19）。19 个文件名称、字节数与 mtime（全部 6月 28 23:01）与 3.6.6 节清单逐项一致：ate_iwpriv_usage.txt 14258、brftph_usage.txt 2207、Doxyfile 101723、FirmwareHistory.txt 3548、header_translation.txt 2471、History_sta_pci.txt 11862、History_sta_usb.txt 12670、History.txt 15838、iwpriv_usage.txt 14819、mainpage.dox 105、mbss_phy.readme 2027、README 2588、README_STA_pci 13366、README_STA_usb 13527、RT2860card.readme 4393、RT_WIFI_Revision_History_2010_April.xls 123904、sta_ate_iwpriv_usage.txt 14253、VxWorks.README 323、wps_iwpriv_usage.txt 5769。

#### 4.6.7 src/mt_wifi/dvt/

当次证据：`ls -la …/src/mt_wifi/dvt | cat -n`：条目 13 个＝文件 12＋目录 include。12 个文件（apps_dvt.c 5326、framework_dvt.c 22916、lp_dvt.c 1521、mdvt.c 12924、mucop_dvt.c 10489、pre_cfg.c 136508、rules.mk 658、sdo_admctrl_dvt.c 22515、sdo_admctrl_dvt_setting.c 11475、txcmdsu_dvt.c 13876、verification_mode.c 43123、wrap_dvt.c 4529）与 include/ 8 文件（dvt_export.h 1082、framework_dvt.h 3462、lp_dvt.h 991、mucop_dvt.h 808、pre_cfg.h 11071、sdo_admctrl_dvt.h 4570、txcmdsu_dvt.h 5484、wrap_dvt.h 0 零字节空文件），名称、字节数、mtime 与 3.6.7 节逐项一致。dvt 子树 find 复核：20 文件，一致。

#### 4.6.8 src/mt_wifi/feature/

当次证据：`ls -la …/src/mt_wifi/feature | cat -n`：条目 22 个，均为目录，无直接文件。22 个子目录名与 3.6.8 节相同；当次对各子目录逐一实测，各目录文件名称、字节数与 mtime（全部 6月 28 23:01）与 3.6.8 节表格逐项一致（band_steering 4、cosr 2、ft 6、ftm 2、hs_r2 4、igmp 2、map 2、mbo 2、mbss_11v 2、mlr 2、mwds 2、oce 3、ps 3、red 2、rrm 4、t2lm 2、twt 2、txbf 7、vow 2、wapp 2、whc 2、wps 5）。feature 子树对账：文件合计 64，目录 22。

#### 4.6.9 src/mt_wifi/hif/

当次证据：`ls -la …/src/mt_wifi/hif | cat -n`：条目 4 个，均为文件：cmm_mac_pci.c 1954、hif_pci.c 6288、mt_io.c 6976、rules.mk 117（mtime 全部 6月 28 23:01）。

#### 4.6.10 src/mt_wifi/hw_ctrl/

当次证据：`ls -la …/src/mt_wifi/hw_ctrl | cat -n`：条目 28 个＝文件 25＋目录 3（hdev、phy、ser_mngr）。本层 25 个文件名称与字节数与 3.6.10 节逐项一致（含 ee_efuse.c 37117 mtime 7月 2 22:38、sr_cmd.c 414794 等），mtime 除 ee_efuse.c 外全部 6月 28 23:01。子目录实测：hdev 4 文件（hdev_basic.c 2832、radio_ctrl.c 4451、rules.mk 171、wmm_ctrl.c 2821）；phy 3 文件（mt_phy.c 1784、phy.c 4409、rules.mk 483）＋phystate/ 1 文件 phystate.c 37381＋rate_ctrl/ 4 文件（ra_cfg.c 55056、ra_ctrl_mt.c 28248、ra_ctrl_mt_drv.c 30010、ra_wrapper_embedded.c 41676）＋txpwr/ 8 文件（dat2h 20912 可执行、dat2h.c 8330、data2h 18704 可执行、data2h.c 10919、Makefile 88、single_sku.c 33272、txpwr.c 8414）＋sku_tables/ 12 文件（Backoff_01.dat 180647 至 Sku_default.dat 157511，名称同 3.6.10 节）；ser_mngr 2 文件（rules.mk 101、ser_mngr.c 22993）。hw_ctrl 子树对账：文件 59、目录 7，与 find 计数一致。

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

include 子树对账：以 find 计数为准——文件 431、目录 45（均不含 include 自身），与第 3.6.11 节规模相等；分块 find 复核值 chip 123、common 39、feature 24、hw_ctrl 66 一致。

#### 4.6.12 src/mt_wifi/license/

当次证据：`ls -la …/src/mt_wifi/license | cat -n`：条目 2 个，均为文件：MTK_LICENSE 2237 字节、NOTICE 6118 字节（mtime 全部 6月 28 23:01）。

#### 4.6.13 src/mt_wifi/mk/

当次证据：`ls -la …/src/mt_wifi/mk | cat -n`：条目 6 个＝文件 4＋目录 2。本层 Makefile 3230、Makefile.lib 3572、Pack_Release.sh 2739 可执行、Release.sh 5888 可执行；config/ 与 obj/ 两目录。实测 config/ 6 文件中 **config_chipset.mk 8128** 为双树差异文件（对侧 9985；本侧 mtime 6月 28 23:01），其余 5 个（config_ap.mk 11113、config_common.mk 4625、config.mk 14274、config_platform.mk 13753、config_sta.mk 3114）与对侧一致；obj/ 12 文件（ap.mk 31、ate.mk 840、chip.mk 553、common.mk 391、dvt.mk 32、feature.mk 939、hif.mk 32、hw_ctrl.mk 162、os.mk 177、profiles.mk 37、protocol.mk 201、sta.mk 32）。mk 子树对账：文件 4＋6＋12＝22，与 find 计数一致。

#### 4.6.14 src/mt_wifi/os/

当次证据：`ls -la …/src/mt_wifi/os | cat -n`：条目 1 个，为目录 linux。os/linux/ 第一层 28 文件（find 复核：28）＋目录 cfg80211、plug_in，28 个文件名称、字节数与 mtime 与 3.6.14 节清单逐项一致（含零字节空文件 config.mk）。cfg80211/ 12 文件逐项一致；plug_in/ 1 文件 Makefile 519＋warp_proxy/（3 文件＋chips/ 10 文件）与 whnat/（24 文件），全部逐项一致。os 子树对账：文件 78、目录 6，与 find 计数一致。

#### 4.6.15 src/mt_wifi/profiles/

当次证据：`ls -la …/src/mt_wifi/profiles | cat -n`：条目 7 个＝文件 5＋目录 2。本层 ap_profile.c 77051、cmm_profile.c 296362、rules.mk 189、sec_profile.c 81073、sta_profile.c 9810。mt7990/ 24 文件、mt7992/ 29 文件，名称与字节数与 3.6.15 节逐项一致；mtime 差异点：本侧 mt7990-sku.dat 与 mt7992-sku.dat 的 mtime 为 7月 1 12:07（对侧为 6月 28 23:01），其余全部 6月 28 23:01。profiles 子树对账：文件 58（find 计数一致），目录 2。

#### 4.6.16 src/mt_wifi/protocol/

当次证据：`ls -la …/src/mt_wifi/protocol | cat -n`：条目 9 个＝文件 5＋目录 4（ac、ax、be、leagcy）。本层 be_basic.c 6647、config_basic.c 8639、mgmt_phy.c 7521、protection.c 1682、rules.mk 184；ac/ 4 文件、ax/ 7 文件、be/ 4 文件、leagcy/ 4 文件（目录名原文即 leagcy），各文件名称与字节数与 3.6.16 节逐项一致。protocol 子树对账：文件 24（find 计数一致），目录 4。

#### 4.6.17 src/mt_wifi/sta/

当次证据：`ls -la …/src/mt_wifi/sta | cat -n`：条目 10 个，均为文件（find 复核：10）：auth_rsp.c 4076、ft_action.c 15710、ft_auth.c 14049、rules.mk 179、sanity.c 18760、sta.c 130788、sta_cfg.c 295087、sta_data.c 75122、sta_sec.c 13197、wpa.c 10481（mtime 全部 6月 28 23:01）。

#### 4.6.18 src/mt_wifi/tools/

当次证据：`ls -la …/src/mt_wifi/tools | cat -n`：条目 5 个＝文件 4＋目录 fw_parser：bin2h 62208 可执行、bin2h.c 43649、build-wifi-ut.sh 4750 可执行、Makefile 54；fw_parser/ 1 文件 get_consys_log.sh 1136。tools 子树对账：文件 5（find 计数一致），目录 1。

#### 4.6.19 src/mt_wifi/wlanif/

当次证据：`ls -la …/src/mt_wifi/wlanif | cat -n`：条目 2 个，均为文件：wlan_event.c 4682、wlan_ioctl.c 48238（mtime 全部 6月 28 23:01）。

mt_wifi 块总对账：一级子目录 18；文件合计 984、子目录合计 135，与块 find 计数一致（分解同 3.6 节末段，两侧规模相等）。本树相对第 3.6 节的内容差异共 5 个文件：chip/mcu/cmm_fw_uni_event.c（301781 对 306381）、chip/mcu/mt_fdb.c（22262 对 22645）、chip/mt7992/mt7992.c（468324 对 469537）、common/capi.c（79811 对 80360）、mk/config/config_chipset.mk（8128 对 9985），另有 profiles 下两个 sku.dat 的 mtime 差异；其余条目三要素逐项相同。

### 4.7 src/mt_wifi_ap/

当次证据：`ls -la …/src/mt_wifi_ap | cat -n`：条目 1 个，为文件，无子目录、无隐藏条目。

```
Makefile   文件 6634 字节 mtime 6月 28 23:01
```

注：此 Makefile 是双树差异文件之一（对侧 7130 字节、mtime 7月 1 15:16；本侧 6634 字节、mtime 6月 28 23:01）。

### 4.8 src/warp_driver/

块规模（find 当次实测）：子目录 14 个（不含块自身）、文件 113 个。本块是 warp 驱动的内嵌副本之二。

`warp_driver/` 本层：条目 1 个，为目录 warp（mtime 8月 5 00:47）。

`warp_driver/warp/`：当次证据 `ls -la …/src/warp_driver/warp | cat -n`：条目 37 个＝文件 32＋目录 5（bin、mcu、regs、tools、warp_platform）。本层 32 个文件中三个为双树差异文件：**Makefile 4227**（对侧 4183）、**warp_proc.c 50109**（对侧 50115）、**warp_ser.c 10955**（对侧 10969）；其余 29 个文件名称与字节数与 3.8 节一致。重要 mtime 差异：本块全部条目的 mtime 为 8月 5 00:47（对侧多为 6月 28 23:01，个别为 7月 1 或 8月 5）。

各子目录：

- `bin/`：4 条目＝3 文件＋1 隐藏文件——7988_WOCPU0_RAM_CODE_release.bin 108952、7988_WOCPU1_RAM_CODE_release.bin 109144、7988_WOCPU2_RAM_CODE_release.bin 109144、`.dummy` 0 字节隐藏占位（mtime 全部 8月 5 00:47）。
- `mcu/`：16 文件 warp_ccif.c 4357、warp_ccif.h 969、warp_cmd.c 2544、warp_cmd.h 2705、warp_evt.c 7600、warp_evt.h 1486、warp_fwdl.c 15517、warp_fwdl.h 2481、warp_msg.c 20033、warp_msg.h 3176、warp_wo.c 22155、warp_wo.h 2448、warp_woctrl.c 13483 可执行（双树差异文件，对侧 13513）、warp_woctrl.h 1021、warp_woif.c 884、warp_woif.h 6643；mtime 全部 8月 5 00:47。注：其中 warp_ccif.c、warp_cmd.c、warp_evt.c、warp_fwdl.c、warp_msg.c、warp_wo.c、warp_woctrl.c 七个 .c 是双树差异文件（第 5 章）。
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

warp_driver 块对账：文件＝warp 第一层 32＋bin 4（含隐藏 .dummy）＋mcu 16＋regs 57（coda 3、coda/reg_v2 2、coda/reg_v2_3 2、reg_v1 6、reg_v2 6、reg_v3 13、reg_v3_1 8、reg_v3_2 17）＋tools 2＋warp_platform 2＝113，与块 find 计数 113 一致；子目录 14，与 find 一致。

### 4.9 src/wlan_hwifi/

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

wlan_hwifi 块对账：文件 159、子目录 16，与块 find 计数一致；本块全部条目三要素与第 3.9 节对应条目逐项相同，且 diff 判定两树该块内容完全相同（第 5 章）。

## 5. 双树对照专节

### 5.1 整体对照输出

当次证据：`diff -rq package/mtk/drivers/mt_wifi7/src package/mtk/drivers/mt_hwifi/src`（2026-08-24）。输出共 18 行，每行形态为"文件 <mt_wifi7 侧路径> 和 <mt_hwifi 侧路径> 不同"；无任何"Only in"行。零 Only in 的含义：两树 src 的目录集合与文件集合完全一致（结构同构），差异仅是部分文件的内容。18 行按出现顺序的左侧路径：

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

为排除整体输出被截断的可能，对五个块逐一 `diff -rq` 复核（2026-08-24）：bin 块与 wlan_hwifi 块退出码 0（零差异）；mt_wifi 块恰 5 行差异、mt_wifi_ap 块恰 1 行、warp_driver 块恰 12 行，三者逐条与上表对应位置一致。分块和 0＋5＋1＋12＋0＝18，与整体 18 行闭合。

### 5.3 差异文件登记（18 个）

| 序 | 相对路径（src/ 下） | 块 | 字节数（mt_wifi7／mt_hwifi） |
|---|---|---|---|
| 1 | mt_wifi/chip/mcu/cmm_fw_uni_event.c | mt_wifi | 306381／301781 |
| 2 | mt_wifi/chip/mcu/mt_fdb.c | mt_wifi | 22645／22262 |
| 3 | mt_wifi/chip/mt7992/mt7992.c | mt_wifi | 469537／468324 |
| 4 | mt_wifi/common/capi.c | mt_wifi | 80360／79811 |
| 5 | mt_wifi/mk/config/config_chipset.mk | mt_wifi | 9985／8128 |
| 6 | mt_wifi_ap/Makefile | mt_wifi_ap | 7130／6634 |
| 7 | warp_driver/warp/Makefile | warp_driver | 4183／4227 |
| 8 | warp_driver/warp/mcu/warp_ccif.c | warp_driver | 4357／4357 |
| 9 | warp_driver/warp/mcu/warp_cmd.c | warp_driver | 2544／2544 |
| 10 | warp_driver/warp/mcu/warp_evt.c | warp_driver | 7600／7600 |
| 11 | warp_driver/warp/mcu/warp_fwdl.c | warp_driver | 15517／15517 |
| 12 | warp_driver/warp/mcu/warp_msg.c | warp_driver | 20033／20033 |
| 13 | warp_driver/warp/mcu/warp_wo.c | warp_driver | 22155／22155 |
| 14 | warp_driver/warp/mcu/warp_woctrl.c | warp_driver | 13513／13483 |
| 15 | warp_driver/warp/regs/reg_v2/warp_hw_v2.c | warp_driver | 134463／134463 |
| 16 | warp_driver/warp/regs/reg_v2/warp_mt7986.c | warp_driver | 12206／12206 |
| 17 | warp_driver/warp/warp_proc.c | warp_driver | 50115／50109 |
| 18 | warp_driver/warp/warp_ser.c | warp_driver | 10969／10955 |

块级分解：mt_wifi 块 5 个、mt_wifi_ap 块 1 个、warp_driver 块 12 个、bin 与 wlan_hwifi 块零个。特别提示：表中第 9 至 13、15、16 共八个文件在两树字节数相同却内容不同——字节数一致不能代替内容比对，内容判定以本节 diff 输出为准。

### 5.4 mtime 差异补充

mtime 不参与 diff 判定，但两树存在成片差异，登记如下（均为当次 ls 实测）：warp_driver 块整体（mt_hwifi 侧）mtime 全部为 8月 5 00:47，而 mt_wifi7 侧多为 6月 28 23:01；chip/mt7992 目录及 mt7992.c 在两树分别为 8月 5 01:02（mt_hwifi）与 8月 6 04:52（mt_wifi7）；profiles 的 mt7990-sku.dat 与 mt7992-sku.dat 两树分别为 7月 1 12:07（mt_hwifi）与 6月 28 23:01（mt_wifi7）。结合背景事实（用户侧回滚噪音），mtime 仅作时点记录，不作任何重要性判断依据。

### 5.5 warp 三副本关系指针

warp 驱动在 drivers 层共有三处副本：独立包 `package/mtk/drivers/warp/`、`mt_wifi7/src/warp_driver/warp/`、`mt_hwifi/src/warp_driver/warp/`。三副本两两存在内容差异的现象与逐项对照已在 v1 第 4.4 节做透（v1 为非永久保留物，此指引仅作线索），本册不重复；本册第 3.8 节与 4.8 节提供两处内嵌副本各自的完整清单。

## 6. 双树全目录总图与落章索引

**口径**：两树 src 结构同构（第 5 章已证），故骨架只画一棵，每行末尾以"3.x／4.x"同时给出该目录在 mt_wifi7 章（第 3 章）与 mt_hwifi 章（第 4 章）的登记小节号——读者从任何一行都能直接翻到对应清单。文件不入本图，文件级登记在各分节。包层与 files/、patches/ 两树不同构（成员不同），单独列出。树内按字母序排列（与各分节 ls 清单一致）。

**对账公式**：本图 src 部分节点 178 行（不含 src 根行），等于任一侧 `find <包>/src -mindepth 1 -type d | wc -l`＝178；加上 src 根行即 179＝`find <包>/src -type d | wc -l`。分块：bin 9＋mt_wifi 136＋mt_wifi_ap 1＋warp_driver 15＋wlan_hwifi 17＝178（均含块自身）。

```
<包>/src/                                          （3.4／4.4）
├── bin/                                           （3.5／4.5）
│   ├── mt7990/                                    （3.5.2／4.5.2）
│   │   ├── mobile/                                （3.5.3／4.5.3）
│   │   └── rebb/                                  （3.5.4／4.5.4）
│   │       ├── 2adie_triband/                     （3.5.5／4.5.5）
│   │       └── ccn34/                             （3.5.6／4.5.6）
│   └── mt7992/                                    （3.5.7／4.5.7）
│       └── rebb/                                  （3.5.8／4.5.8）
│           └── ccn34/                             （3.5.9／4.5.9）
├── mt_wifi/                                       （3.6／4.6）
│   ├── ap/                                        （3.6.2／4.6.2）
│   ├── ate/                                       （3.6.3／4.6.3）
│   │   ├── include/                               （同上）
│   │   ├── mt_mac/                                （同上）
│   │   └── wlan_service/                          （同上）
│   │       ├── agent/                             （同上）
│   │       ├── glue/                              （同上）
│   │       │   ├── hal/                           （同上）
│   │       │   │   ├── include/                   （同上）
│   │       │   │   └── logan/                     （同上）
│   │       │   └── osal/                          （同上）
│   │       │       ├── include/                   （同上）
│   │       │       └── logan/                     （同上）
│   │       ├── include/                           （同上）
│   │       └── service/                           （同上）
│   │           └── include/                       （同上）
│   ├── chip/                                      （3.6.4／4.6.4）
│   │   ├── mac_mt/                                （同上）
│   │   ├── mcu/                                   （同上）
│   │   ├── mt7990/                                （同上）
│   │   └── mt7992/                                （同上）
│   ├── common/                                    （3.6.5／4.6.5）
│   │   ├── bss_mngr/                              （同上）
│   │   ├── dbg_txcmd/                             （同上）
│   │   │   └── include/                           （同上）
│   │   ├── fsm/                                   （同上）
│   │   ├── mgmt/                                  （同上）
│   │   ├── performance/                           （同上）
│   │   └── security/                              （同上）
│   │       ├── pmf/                               （同上）
│   │       └── wpa3/                              （同上）
│   ├── doc/                                       （3.6.6／4.6.6）
│   ├── dvt/                                       （3.6.7／4.6.7）
│   │   └── include/                               （同上）
│   ├── feature/                                   （3.6.8／4.6.8）
│   │   ├── band_steering/                         （同上）
│   │   ├── cosr/                                  （同上）
│   │   ├── ft/                                    （同上）
│   │   ├── ftm/                                   （同上）
│   │   ├── hs_r2/                                 （同上）
│   │   ├── igmp/                                  （同上）
│   │   ├── map/                                   （同上）
│   │   ├── mbo/                                   （同上）
│   │   ├── mbss_11v/                              （同上）
│   │   ├── mlr/                                   （同上）
│   │   ├── mwds/                                  （同上）
│   │   ├── oce/                                   （同上）
│   │   ├── ps/                                    （同上）
│   │   ├── red/                                   （同上）
│   │   ├── rrm/                                   （同上）
│   │   ├── t2lm/                                  （同上）
│   │   ├── twt/                                   （同上）
│   │   ├── txbf/                                  （同上）
│   │   ├── vow/                                   （同上）
│   │   ├── wapp/                                  （同上）
│   │   ├── whc/                                   （同上）
│   │   └── wps/                                   （同上）
│   ├── hif/                                       （3.6.9／4.6.9）
│   ├── hw_ctrl/                                   （3.6.10／4.6.10）
│   │   ├── hdev/                                  （同上）
│   │   ├── phy/                                   （同上）
│   │   │   ├── phystate/                          （同上）
│   │   │   ├── rate_ctrl/                         （同上）
│   │   │   └── txpwr/                             （同上）
│   │   │       └── sku_tables/                    （同上）
│   │   └── ser_mngr/                              （同上）
│   ├── include/                                   （3.6.11／4.6.11）
│   │   ├── ap/                                    （同上）
│   │   ├── chip/                                  （同上）
│   │   │   ├── mac_mt/                            （同上）
│   │   │   │   ├── bmac/                          （同上）
│   │   │   │   ├── dmac/                          （同上）
│   │   │   │   └── fmac/                          （同上）
│   │   │   ├── mt7990_coda/                       （同上）
│   │   │   └── mt7992_coda/                       （同上）
│   │   ├── common/                                （同上）
│   │   │   ├── fsm/                               （同上）
│   │   │   ├── iface/                             （同上）
│   │   │   ├── mgmt/                              （同上）
│   │   │   └── security/                          （同上）
│   │   ├── dvt/                                   （同上）
│   │   │   └── verification/                      （同上）
│   │   ├── feature/                               （同上）
│   │   │   ├── band_steering/                     （同上）
│   │   │   ├── cosr/                              （同上）
│   │   │   ├── ft/                                （同上）
│   │   │   ├── ftm/                               （同上）
│   │   │   ├── igmp/                              （同上）
│   │   │   ├── mbss_11v/                          （同上）
│   │   │   ├── mlr/                               （同上）
│   │   │   ├── red/                               （同上）
│   │   │   ├── t2lm/                              （同上）
│   │   │   ├── twt/                               （同上）
│   │   │   ├── txbf/                              （同上）
│   │   │   ├── wapp/                              （同上）
│   │   │   └── wps/                               （同上）
│   │   ├── hif/                                   （同上）
│   │   ├── hw_ctrl/                               （同上）
│   │   │   ├── eeprom/                            （同上）
│   │   │   ├── hdev/                              （同上）
│   │   │   ├── mcu_hdr/                           （同上）
│   │   │   ├── phy/                               （同上）
│   │   │   │   └── txpwr/                         （同上）
│   │   │   ├── phystate/                          （同上）
│   │   │   └── rate_ctrl/                         （同上）
│   │   ├── mcu/                                   （同上）
│   │   ├── os/                                    （同上）
│   │   │   └── cfg80211/                          （同上）
│   │   ├── protocol/                              （同上）
│   │   ├── sniffer/                               （同上）
│   │   ├── sta/                                   （同上）
│   │   └── wlanif/                                （同上）
│   ├── license/                                   （3.6.12／4.6.12）
│   ├── mk/                                        （3.6.13／4.6.13）
│   │   ├── config/                                （同上）
│   │   └── obj/                                   （同上）
│   ├── os/                                        （3.6.14／4.6.14）
│   │   └── linux/                                 （同上）
│   │       ├── cfg80211/                          （同上）
│   │       └── plug_in/                           （同上）
│   │           ├── warp_proxy/                    （同上）
│   │           │   └── chips/                     （同上）
│   │           └── whnat/                         （同上）
│   ├── profiles/                                  （3.6.15／4.6.15）
│   │   ├── mt7990/                                （同上）
│   │   └── mt7992/                                （同上）
│   ├── protocol/                                  （3.6.16／4.6.16）
│   │   ├── ac/                                    （同上）
│   │   ├── ax/                                    （同上）
│   │   ├── be/                                    （同上）
│   │   └── leagcy/                                （同上）
│   ├── sta/                                       （3.6.17／4.6.17）
│   ├── tools/                                     （3.6.18／4.6.18）
│   │   └── fw_parser/                             （同上）
│   └── wlanif/                                    （3.6.19／4.6.19）
├── mt_wifi_ap/                                    （3.7／4.7）
├── warp_driver/                                   （3.8／4.8）
│   └── warp/                                      （同上）
│       ├── bin/                                   （同上）
│       ├── mcu/                                   （同上）
│       ├── regs/                                  （同上）
│       │   ├── coda/                              （同上）
│       │   │   ├── reg_v2/                        （同上）
│       │   │   └── reg_v2_3/                      （同上）
│       │   ├── reg_v1/                            （同上）
│       │   ├── reg_v2/                            （同上）
│       │   ├── reg_v3/                            （同上）
│       │   ├── reg_v3_1/                          （同上）
│       │   └── reg_v3_2/                          （同上）
│       ├── tools/                                 （同上）
│       └── warp_platform/                         （同上）
└── wlan_hwifi/                                    （3.9／4.9）
    ├── bus/                                       （同上）
    ├── chips/                                     （同上）
    │   ├── mt7990/                                （同上）
    │   └── mt7992/                                （同上）
    ├── doc/                                       （同上）
    ├── firmware/                                  （同上）
    ├── interface/                                 （同上）
    ├── mcu/                                       （同上）
    ├── scripts/                                   （同上）
    │   └── hwifi.package/                         （同上）
    └── tools/                                     （同上）
        ├── colgin/                                （同上）
        │   └── wlan_hwifi/                        （同上）
        ├── mt7915_coda/                           （同上）
        ├── mt7990_coda/                           （同上）
        └── mt7992_coda/                           （同上）
```

包层与 files/、patches/（两树不同构，分别索引）：mt_wifi7 包层见 3.1 节，其 files/ 见 3.2 节（8 文件）、patches/ 见 3.3 节（3 文件）；mt_hwifi 包层见 4.1 节，其 files/ 见 4.2 节（10 目录 45 文件）、patches/ 见 4.3 节（1 文件）。

## 7. 自我声明

### 7.1 覆盖口径

本册覆盖 `package/mtk/drivers/mt_wifi7/` 与 `package/mtk/drivers/mt_hwifi/` 两棵树的全部目录与文件：mt_wifi7 计 182 目录（含自身）、1379 文件；mt_hwifi 计 192 目录、1412 文件；两树合计 374 目录、2791 文件。所有目录逐层 ls -la 实测并登记，所有汇总数字来自 find/wc -l 或 cat -n 序号的当次输出。无抽样、无"以部分推断总体"。

### 7.2 登记数量核对（全部为工具输出）

| 对象 | 目录 | 文件 | 核对方式 |
|---|---|---|---|
| mt_wifi7 全树 | 182（含自身） | 1379 | find -type d/-type f 分测 |
| ├ 包层＋files＋patches | 3 | 15 | ls 实测 4＋8＋3 |
| └ src/bin | 9 | 107 | find；分层 4＋16＋5＋3＋67＋12 |
| └ src/mt_wifi | 136 | 984 | find；分块和闭合 |
| └ src/mt_wifi_ap | 1 | 1 | find |
| └ src/warp_driver | 15 | 113 | find；regs 57 分目录闭合 |
| └ src/wlan_hwifi | 17 | 159 | find；分块和闭合 |
| mt_hwifi 全树 | 192（含自身） | 1412 | find 分测 |
| ├ 包层＋files＋patches | 13 | 48 | 包层 2＋files 45＋patches 1 |
| └ src 五块 | 179（含 src） | 1364 | find 分测，与 mt_wifi7/src 相等 |

### 7.3 方法声明与已知局限

- 本册不读任何文件正文、不做 rz 扫描、不做编译归属分析；混合编译状态仅作背景登记。
- diff -rq 判定的是内容异同；字节数相同不代表内容相同（实证：warp_hw_v2.c 等 8 个差异文件两侧字节相等但内容不同，见 5.3 表）。
- mtime 含用户侧回滚噪音，仅作时点记录；ls 对六个月内时间省略年份，按原样登记。
- 隐藏条目核查结果：mt_wifi7/src/warp_driver/warp/bin/.dummy（0 字节）、mt_hwifi/src/warp_driver/warp/bin/.dummy（0 字节）、两树 src/wlan_hwifi/.checkpatch.conf（104 字节）；其余目录的 ls -la 口径未见其他点开头条目。
- v1 中 drivers 其余三包（warp 独立包、wifi-profile、mt_wifi_cmn）不在本册范围；v1 第 4.4 节的三副本对照亦未在本册重复。

### 7.4 数据来源与时点基准

基准时点：2026 年 08 月 24 日（date 实测 `2026年 08月 24日 星期一 16:10:52 CST`）。全部证据为本会话当次执行的 ls -la、find、diff -rq 输出；文中引用 v1 处均为线索指引，非证据来源。本册为 tmp/ 下非永久保留物。











