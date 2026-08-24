# 仓库目录档案 02：package/

## 1. 文件头

**性质**：本册是 package/ 目录的总图档案——总树＋第一层 12 目录分节＋第二层清单＋构建文件分布统计；其中 kernel 节（3.7）为深入轮全量档，其余各节保持浅层。是测绘不是探索：每个对象在哪、叫什么、多大，逐字登记。读者是不带任何上下文的人，看完本册不看仓库也知道 package/ 的结构轮廓；对 kernel 还能下钻到每个文件。package/mtk/drivers 等其余核心块的深入测绘由后续分册或后续轮次承担。

**范围声明**：
- 只测结构本体：目录树、第二层包目录清单（含规模统计）与第二层直接文件清单；kernel 节另深入到叶子（仍只测结构：名称、字节数、mtime）。
- 不登记文件行数，不读 package/ 下任何文件的正文，不做内容判断。
- 不做 rz 标记扫描（修改痕迹另有登记处）。
- 不做编译归属/编译面分析（内容层不归本册）。

**基准日期**：建造轮 2026 年 08 月 23 日（当次 date 实测输出：`2026年 08月 23日 星期日 19:57:42 CST`）；kernel 深入轮 2026 年 08 月 24 日（当次 date 实测，基准时刻见第 5 节数据来源）。文中全部 mtime 均为对应测绘时点快照，仅表明时点，不作论证依据；ls 对六个月内的 mtime 省略年份，本册按其原样登记（如 `6月 28 23:01`，年份即基准年 2026）。

**口径声明**：
- 测绘方式：逐层 `ls -l <路径> | cat -n`（建造轮）／`ls -la <路径> | cat -n`（kernel 深入轮，含隐藏文件）全量输出，一层看完再进下一层；规模统计用 `find <路径> | wc -l` 纯计数；不用 find 递归拍平做清单。
- 目录节点：名称一行；目录自身的字节数无意义，不登记。
- 文件条目：名称＋字节数＋mtime，从当次 ls 输出逐字复制。
- 第二层包目录行内标注规模统计：内含子目录数／文件数（子目录数为 `find ... -mindepth 1 -type d | wc -l` 实测，文件数为 `find ... -type f | wc -l` 实测）；第三层起不进，标注"未深入"（kernel 除外，见深度分档声明）。
- 同名/多副本现象：就地标注现象与另一处位置，只记现象不分析。
- 负结论（"不存在/没有"类）：换至少一条路径再验一次后才允许写下。

**深度分档声明**：
- 本体登记档：package/ 根层直接文件（Makefile）全部登记；12 个第一层子目录各占一行并展开到第二层。
- kernel 深入轮全量档（3.7 节）：package/kernel/ 的 34 个包逐包进入内部到叶子——包层文件与全部子目录、文件条目逐条登记（名称＋字节数＋mtime），按包分小段推进、各段带规模统计括注，lantiq 与 mac80211 两块及节末另设计数核对段；本档内无未登记的文件或子目录。
- 第二层登记档（除 kernel 外）：各第一层目录下的包目录逐个占一行（带规模统计），直接文件全部登记；第三层起一律不进。
- 未深入档（只占行）：`package/mtk/` 第二层 drivers、applications 各占一行，标"深入见后续分册"；`package/feeds/` 按当次实测构成如实登记。

**形态参照指引**：本册节结构与树的画法学自同库已验收的 `tmp/ai-sessions/仓库目录档案/01-target.md`（文件头/总树/分节/自我声明的骨架，分支线 │ ├─ └─ 完整、条目行格式统一的画法）。注：tmp/ 下文件非永久保留物，此路径仅作线索使用。

## 2. package 总树节

当次证据：`ls -l package | cat -n`（2026-08-23）。根层成员共 13 个：直接文件 1 个，子目录 12 个。规模括注（2026-08-24 kernel 全查轮补充）：各第一层目录行尾"内含 N 子目录 M 文件"为 `find package/<目录> -mindepth 1 -type d | wc -l`／`find package/<目录> -type f | wc -l` 当次实测（2026-08-24），其中 9 项与第 3 节各分节计数核对段的既有合计逐项一致（boot、devel、emortal、firmware、kernel、libs、network、system、utils），base-files、feeds、mtk 三项为本轮新增实测；feeds 行另注链接总数引自第 5 章登记数量声明。

```
package/
├── Makefile         文件 6188 字节 mtime 6月 28 23:01（OpenWrt 包层总入口 Makefile，名称按登记、内容未读）
├── base-files/      第一层目录——展开到第二层，见第 3.1 节（内含 25 子目录 96 文件）
├── boot/            第一层目录——展开到第二层，见第 3.2 节（内含 99 子目录 488 文件）
├── devel/           第一层目录——展开到第二层，见第 3.3 节（内含 19 子目录 24 文件）
├── emortal/         第一层目录——展开到第二层，见第 3.4 节（内含 15 子目录 23 文件）
├── feeds/           第一层目录——feed 落点目录，按当次实测构成登记，见第 3.5 节（内含 4 个符号链接落点目录共 2017 个链接；普通文件 0）
├── firmware/        第一层目录——展开到第二层，见第 3.6 节（内含 34 子目录 51 文件）
├── kernel/          第一层目录——展开到第二层，见第 3.7 节（内含 123 子目录 579 文件）
├── libs/            第一层目录——展开到第二层，见第 3.8 节（内含 104 子目录 126 文件）
├── mtk/             第一层目录——第二层占行不进内部（drivers、applications 深入见后续分册），见第 3.9 节（内含 1337 子目录 4228 文件）
├── network/         第一层目录——展开到第二层，见第 3.10 节（内含 219 子目录 866 文件）
├── system/          第一层目录——展开到第二层，见第 3.11 节（内含 60 子目录 83 文件）
└── utils/           第一层目录——展开到第二层，见第 3.12 节（内含 132 子目录 212 文件）
```

旁证：`ls -l package` 中各第一层目录的硬链接数（= 2 ＋ 直接子目录数）为——base-files 3、boot 43、devel 13、emortal 8、feeds 6、firmware 20、kernel 36、libs 48、mtk 4、network 6、system 23、utils 47；与第 3 节各分节的第二层实测子目录数逐项对照。

## 3. 第一层分节

### 3.1 base-files/

当次证据：`ls -l package/base-files | cat -n`（2026-08-23）。第二层成员共 3 个：直接文件 2 个＋子目录 1 个。规模统计（`find package/base-files -mindepth 1 -type d | wc -l`＝25；`find package/base-files -type f | wc -l`＝96）。

```
package/base-files/
├── files/           目录占一行不进内部（内含 24 子目录 94 普通文件＋1 个符号链接，未深入）
├── image-config.in  文件 8980 字节 mtime 6月 28 23:01
└── Makefile         文件 8629 字节 mtime 6月 28 23:01
```

计数核对（2026-08-23 当次实测）：files/ 内含子目录 `find package/base-files/files -mindepth 1 -type d | wc -l`＝24；普通文件 `find package/base-files/files -type f | wc -l`＝94；符号链接 `find package/base-files/files -type l | wc -l`＝1（该链接未展开登记）。base-files 根层硬链接数 3＝2＋1 子目录，与实测一致。

### 3.2 boot/

当次证据：`ls -l package/boot | cat -n`（2026-08-23）。第二层成员共 41 个，全部为包子目录，无直接文件。规模统计为逐包 `find <包> -mindepth 1 -type d | wc -l`／`find <包> -type f | wc -l` 当次实测（内含子目录数／文件数）。

```
package/boot/
├── apex/                            （内含 0 子目录 1 文件）
├── arm-trusted-firmware-bcm63xx/    （内含 0 子目录 1 文件）
├── arm-trusted-firmware-mediatek/   （内含 1 子目录 6 文件；名称含 mediatek——本仓设备平台所在，深入见后续分册）
├── arm-trusted-firmware-mvebu/      （内含 4 子目录 7 文件）
├── arm-trusted-firmware-rockchip/   （内含 1 子目录 3 文件）
├── arm-trusted-firmware-stm32/      （内含 0 子目录 1 文件）
├── arm-trusted-firmware-sunxi/      （内含 0 子目录 1 文件）
├── arm-trusted-firmware-tools/      （内含 3 子目录 3 文件）
├── at91bootstrap/                   （内含 0 子目录 2 文件）
├── fconfig/                         （内含 0 子目录 1 文件）
├── grub2/                           （内含 4 子目录 5 文件）
├── imx-bootlets/                    （内含 1 子目录 4 文件）
├── kexec-tools/                     （内含 2 子目录 7 文件）
├── kobs-ng/                         （内含 1 子目录 5 文件）
├── mt7623n-preloader/               （内含 0 子目录 1 文件）
├── opensbi/                         （内含 0 子目录 1 文件）
├── optee-os-stm32/                  （内含 0 子目录 1 文件）
├── tfa-layerscape/                  （内含 3 子目录 4 文件）
├── uboot-armsr/                     （内含 1 子目录 2 文件）
├── uboot-at91/                      （内含 1 子目录 2 文件）
├── uboot-ath79/                     （内含 3 子目录 4 文件）
├── uboot-bcm4908/                   （内含 1 子目录 4 文件）
├── uboot-bcm53xx/                   （内含 0 子目录 1 文件）
├── uboot-bmips/                     （内含 0 子目录 1 文件）
├── uboot-d1/                        （内含 1 子目录 96 文件）
├── uboot-envtools/                  （内含 2 子目录 34 文件）
├── uboot-fritz4040/                 （内含 0 子目录 1 文件）
├── uboot-imx/                       （内含 1 子目录 2 文件）
├── uboot-kirkwood/                  （内含 1 子目录 18 文件）
├── uboot-lantiq/                    （内含 1 子目录 55 文件）
├── uboot-layerscape/                （内含 2 子目录 21 文件）
├── uboot-mediatek/                  （内含 3 子目录 114 文件；名称含 mediatek——本仓设备平台所在，深入见后续分册）
├── uboot-mvebu/                     （内含 3 子目录 3 文件）
├── uboot-mxs/                       （内含 3 子目录 2 文件）
├── uboot-omap/                      （内含 1 子目录 2 文件）
├── uboot-rockchip/                  （内含 8 子目录 42 文件）
├── uboot-sifiveu/                   （内含 1 子目录 11 文件）
├── uboot-stm32/                     （内含 0 子目录 1 文件）
├── uboot-sunxi/                     （内含 1 子目录 13 文件）
├── uboot-tegra/                     （内含 0 子目录 1 文件）
└── uboot-zynq/                      （内含 4 子目录 4 文件）
```

计数核对：41 个包的内部子目录数合计 58，加 41 个包自身＝99，与 `find package/boot -mindepth 1 -type d | wc -l`＝99 一致；41 个包的文件数合计 488，与 `find package/boot -type f | wc -l`＝488 一致。boot 根层硬链接数 43＝2＋41 子目录，与实测一致。

### 3.3 devel/

当次证据：`ls -l package/devel | cat -n`（2026-08-23）。第二层成员共 11 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/devel/
├── binutils/        （内含 1 子目录 2 文件）
├── gdb/             （内含 1 子目录 5 文件）
├── gperf/           （内含 2 子目录 1 文件）
├── kselftests-bpf/  （内含 0 子目录 1 文件）
├── leds/            （内含 0 子目录 1 文件）
├── perf/            （内含 0 子目录 1 文件）
├── ply/             （内含 1 子目录 2 文件）
├── strace/          （内含 1 子目录 2 文件）
├── tmon/            （内含 0 子目录 1 文件）
├── trace-cmd/       （内含 0 子目录 1 文件）
└── valgrind/        （内含 2 子目录 7 文件）
```

计数核对：各包内部子目录数合计 8，加 11 个包自身＝19，与全子树实测 19 一致；文件数合计 24，与全子树实测 24 一致。devel 根层硬链接数 13＝2＋11 子目录，与实测一致。

### 3.4 emortal/

当次证据：`ls -l package/emortal | cat -n`（2026-08-23）。第二层成员共 6 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/emortal/
├── autocore/          （内含 4 子目录 8 文件）
├── autoksmbd/         （内含 1 子目录 2 文件）
├── automount/         （内含 1 子目录 4 文件）
├── autosamba/         （内含 1 子目录 2 文件）
├── cpufreq/           （内含 1 子目录 4 文件）
└── default-settings/  （内含 1 子目录 3 文件）
```

计数核对：各包内部子目录数合计 9，加 6 个包自身＝15，与全子树实测 15 一致；文件数合计 23，与全子树实测 23 一致。emortal 根层硬链接数 8＝2＋6 子目录，与实测一致。

### 3.5 feeds/

当次证据：`ls -l package/feeds | cat -n`（2026-08-23）。第二层成员共 4 个，全部为目录：luci、packages、routing、telephony。feeds 根层硬链接数 6＝2＋4 子目录，与实测一致。

**构成实测结论**：package/feeds/ 是 feed 落点目录——4 个子目录内部没有任何真实子目录或真实文件，全部成员是符号链接（`lrwxrwxrwx`），统一指向仓库根 `feeds/<feed 名>/` 下的对应包源（相对路径 `../../../feeds/...`）。这正是 OpenWrt feed 安装机制的产物形态；因此本节对这 4 个目录不按"包子目录＋规模统计"登记，而按符号链接构成如实登记。抽样验证：`ls -d feeds/luci/applications feeds/packages/utils feeds/routing/olsrd feeds/telephony/net/yate` 四个链接目标均存在（2026-08-23）。

```
package/feeds/
├── luci/       符号链接落点，共 235 个链接，见下文
├── packages/   符号链接落点，共 1715 个链接，见下文
├── routing/    符号链接落点，共 29 个链接，见下文
└── telephony/  符号链接落点，共 38 个链接，见下文
```

**luci/**（235 个链接）：全部指向 `../../../feeds/luci/<feed 内分类>/<包名>`，涉及分类有 applications、modules、libs、protocols、themes、collections、contrib/package。计数两路一致：`ls -l | cat -n` 末序号 236 减总计行＝235；`ls -1 | wc -l`＝235。首尾抽样（从当次输出逐字复制，其余 230 个同构省略）：

```
csstidy        -> ../../../feeds/luci/contrib/package/csstidy
luci           -> ../../../feeds/luci/collections/luci
luci-app-3cat  -> ../../../feeds/luci/applications/luci-app-3cat
（中略）
ucode-mod-html -> ../../../feeds/luci/contrib/package/ucode-mod-html
ucode-mod-lua  -> ../../../feeds/luci/contrib/package/ucode-mod-lua
```

**packages/**（1715 个链接）：全部指向 `../../../feeds/packages/<feed 内分类>/<包名>`，涉及分类有 admin、devel、fonts、ipv6、kernel、lang、libs、mail、multimedia、net、sound、utils 等。计数三路一致：`ls -l | wc -l` 行数 1716 减总计行、`ls -1 | wc -l`＝1715、`find -mindepth 1 | wc -l`＝1715。首部抽样（逐字复制，其余同构省略）：

```
2to3         -> ../../../feeds/packages/lang/python/2to3
3proxy       -> ../../../feeds/packages/net/3proxy
7z           -> ../../../feeds/packages/utils/7z
aardvark-dns -> ../../../feeds/packages/net/aardvark-dns
acl          -> ../../../feeds/packages/utils/acl
```

**routing/**（29 个链接）：该 feed 无分类层，全部直接指向 `../../../feeds/routing/<包名>`，全名单如下（逐字复制自 `ls -l package/feeds/routing | cat -n`，2026-08-23）：

ahcpd、alfred、babeld、babel-pinger、batctl、batman-adv、batmand、bird2、bird3、bmx7、cjdns、hnetd、luci-app-cjdns、luci-app-olsrd2、mesh11sd、minimalist-pcproxy、naywatch、ndppd、nodogsplash、ohybridproxy、olsrd、oonf-dlep-proxy、oonf-dlep-radio、oonf-init-scripts、oonf-olsrd2、opennds、pimbd、prince、vis

**telephony/**（38 个链接）：全部指向 `../../../feeds/telephony/<net|libs>/<包名>`，全名单如下（逐字复制自 `ls -l package/feeds/telephony | cat -n`，2026-08-23）：

asterisk、asterisk-chan-dongle、asterisk-chan-lantiq、asterisk-chan-sccp、asterisk-g72x、asterisk-opus、baresip、bcg729、coturn、dahdi-linux、dahdi-tools、freeswitch、freeswitch-mod-bcg729、freetdm、gsmlib、iksemel、kamailio、libctb、libks、libosip2、libpri、libsrtp、miax、pcapsipdump、pjproject、re、rem、rtpengine、rtpproxy、signalwire-client-c、sipgrep、sipp、siproxd、sngrep、sofia-sip、spandsp、spandsp3、yate

**mtime 现象记录**（不作论证依据）：四个落点内链接的 mtime 绝大多数为 `8月  4 04:35`，另有少量为 `8月  4 06:40`（如 luci 的 luci-base、luci-mod-admin-full、packages 的 cgi-io 等）。只记现象。

### 3.6 firmware/

当次证据：`ls -l package/firmware | cat -n`（2026-08-23）。第二层成员共 18 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/firmware/
├── armbian-firmware/             （内含 0 子目录 1 文件）
├── ath10k-ct-firmware/           （内含 0 子目录 1 文件）
├── ath11k-firmware/              （内含 0 子目录 1 文件）
├── brcmfmac4366c0-firmware-k3/   （内含 1 子目录 2 文件）
├── broadcom-sprom/               （内含 0 子目录 1 文件）
├── cypress-firmware/             （内含 0 子目录 1 文件）
├── cypress-nvram/                （内含 1 子目录 2 文件）
├── intel-microcode/              （内含 0 子目录 1 文件）
├── ipq-wifi/                     （内含 0 子目录 1 文件）
├── ixp4xx-microcode/             （内含 1 子目录 3 文件）
├── lantiq/                       （内含 4 子目录 4 文件）
├── layerscape/                   （内含 7 子目录 7 文件）
├── linux-firmware/               （内含 0 子目录 18 文件）
├── murata-firmware/              （内含 0 子目录 1 文件）
├── murata-nvram/                 （内含 1 子目录 2 文件）
├── omnia-mcu-firmware/           （内含 0 子目录 1 文件）
├── prism54-firmware/             （内含 0 子目录 1 文件）
└── wireless-regdb/               （内含 1 子目录 3 文件）
```

计数核对：各包内部子目录数合计 16，加 18 个包自身＝34，与全子树实测 34 一致；文件数合计 51，与全子树实测 51 一致。firmware 根层硬链接数 20＝2＋18 子目录，与实测一致。

### 3.7 kernel/（深入轮全量档）

当次证据：`ls -la package/kernel | cat -n` 第一层一次＋逐包 `ls -la <各层目录> | cat -n` 进入内部到叶子（2026-08-24 kernel 深入轮，基准时刻见第 5 节）。第一层成员共 34 个，全部为包子目录、无直接文件；清单与计数互证：`find package/kernel -mindepth 1 -type d | wc -l`＝123（含 34 个包自身）、`find package/kernel -type f | wc -l`＝579、符号链接 `find package/kernel -type l | wc -l`＝0、隐藏条目 `find package/kernel -name ".*"` 零命中（与第一层 ls -la 双路径互证）。内部登记按包分小段推进（第一层清单输出原样顺序），各小段内清单为 ls 输出原样顺序；小段标题括注口径（2026-08-24 kernel 全查轮按实际执行订正）：直接文件数指包根层的普通文件；子树目录节点数由 `find <包> -mindepth 1 -type d | wc -l` 实测（不含包自身）；子树文件数为该包各展开清单的文件条目合计（不含包根层直接文件；各包 find 总数＝直接文件数＋子树文件数，见节末计数核对的 find 分项）。

**ath10k-ct/**（直接文件 1＋子树 1 目录节点 11 文件）：

```
package/kernel/ath10k-ct/
├── Makefile                          文件 3386 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/ath10k-ct/patches/
├── 001-patch-version.patch                                          文件 467 字节 mtime 6月 28 23:01
├── 002-ath10k-6.10-remove-unsupported-feature.patch                 文件 404 字节 mtime 6月 28 23:01
├── 010-api_update.patch                                             文件 1150 字节 mtime 6月 28 23:01
├── 201-wifi-ath10k-add-LED-and-GPIO-controlling-support-for.patch   文件 19076 字节 mtime 6月 28 23:01
├── 202-ath10k-use-tpt-trigger-by-default.patch                      文件 1667 字节 mtime 6月 28 23:01
├── 205-ath10k-ct-silence-warning-caused-by-unsupported-retr.patch   文件 996 字节 mtime 6月 28 23:01
├── 206-ath10k-ct-silence-noisy-log-caused-by-flushing-queue.patch   文件 1382 字节 mtime 6月 28 23:01
├── 300-fix-fortify-checking-error.patch                             文件 496 字节 mtime 6月 28 23:01
├── 960-0010-ath10k-limit-htt-rx-ring-size.patch                     文件 428 字节 mtime 6月 28 23:01
├── 960-0011-ath10k-limit-pci-buffer-size.patch                      文件 1164 字节 mtime 6月 28 23:01
└── 988-ath10k-always-use-mac80211-loss-detection.patch              文件 1056 字节 mtime 6月 28 23:01
```

**bcm27xx-gpu-fw/**（叶子包，1 文件）：

```
package/kernel/bcm27xx-gpu-fw/
└── Makefile                          文件 1808 字节 mtime 6月 28 23:01
```

**bcm63xx-cfe/**（叶子包，1 文件）：

```
package/kernel/bcm63xx-cfe/
└── Makefile                          文件 952 字节 mtime 6月 28 23:01
```

**bpf-headers/**（直接文件 1＋子树 5 目录节点 4 文件）：

```
package/kernel/bpf-headers/
├── files/                            目录——叶子，见下
├── Makefile                          文件 3609 字节 mtime 6月 28 23:01
├── patches/                          目录——叶子，见下
└── src/                              目录——无直接文件，子目录 include 展开见下
```

```
package/kernel/bpf-headers/files/
└── stdarg.h                          文件 335 字节 mtime 6月 28 23:01
```

```
package/kernel/bpf-headers/patches/
├── 100-support_hz_300.patch                                        文件 486 字节 mtime 6月 28 23:01
└── 102-net-flow_offload-use-NL_SET_ERR_MSG-instead-of-NL_SE.patch  文件 1574 字节 mtime 6月 28 23:01
```

```
package/kernel/bpf-headers/src/include/generated/
└── bounds.h                          文件 318 字节 mtime 6月 28 23:01
```

**button-hotplug/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/button-hotplug/
├── Makefile                          文件 854 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/button-hotplug/src/
├── button-hotplug.c                  文件 7436 字节 mtime 6月 28 23:01
└── Makefile                          文件 26 字节 mtime 6月 28 23:01
```

**cryptodev-linux/**（直接文件 1＋子树 1 目录节点 4 文件）：

```
package/kernel/cryptodev-linux/
├── Makefile                          文件 1648 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/cryptodev-linux/patches/
├── 0001-cryptodev_verbosity-fix-build-for-linux-6.4.patch          文件 1094 字节 mtime 6月 28 23:01
├── 0001-zero-copy-fix-build-for-linux-6.4.patch                    文件 1029 字节 mtime 6月 28 23:01
├── 0003-move-recent-linux-version-ifdefs-from-v6.4-to-v6.5.patch   文件 2232 字节 mtime 6月 28 23:01
└── 0004-fix-build-for-linux-6.7-rc1.patch                          文件 1193 字节 mtime 6月 28 23:01
```

**dtc/**（叶子包内单子目录，1 子目录节点 1 文件；包根层无直接文件）：

```
package/kernel/dtc/
└── patches/                          目录——叶子，见下
```

```
package/kernel/dtc/patches/
└── 0001-scripts-dtc-Update-to-version-with-overlays.patch          文件 17001 字节 mtime 6月 28 23:01
```

**gpio-button-hotplug/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/gpio-button-hotplug/
├── Makefile                          文件 1062 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/gpio-button-hotplug/src/
├── gpio-button-hotplug.c             文件 17291 字节 mtime 6月 28 23:01
└── Makefile                          文件 31 字节 mtime 6月 28 23:01
```

**gpio-nct5104d/**（直接文件 1＋子树 1 目录节点 3 文件）：

```
package/kernel/gpio-nct5104d/
├── Makefile                          文件 1146 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/gpio-nct5104d/src/
├── gpio-nct5104d.c                   文件 9370 字节 mtime 6月 28 23:01
├── Kconfig                           文件 187 字节 mtime 6月 28 23:01
└── Makefile                          文件 50 字节 mtime 6月 28 23:01
```

**lantiq/**（名称含 lantiq——上游平台包，非本设备平台；17 个子包目录、无直接文件，逐子包推进见下；各子包统计口径同本节开头声明）：

**lantiq/ltq-adsl/**（直接文件 2＋子树 1 目录节点 13 文件）：

```
package/kernel/lantiq/ltq-adsl/
├── Config.in                         文件 149 字节 mtime 6月 28 23:01
├── Makefile                          文件 2599 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-adsl/patches/
├── 020-not-leak-cflags.patch                                       文件 1632 字节 mtime 6月 28 23:01
├── 100-dsl_compat.patch                                            文件 39743 字节 mtime 6月 28 23:01
├── 110-fix_status_polling_loop.patch                               文件 439 字节 mtime 6月 28 23:01
├── 120-platform.patch                                              文件 1849 字节 mtime 6月 28 23:01
├── 130-linux3.8.patch                                              文件 4587 字节 mtime 6月 28 23:01
├── 140-linux_3.18.patch                                            文件 1371 字节 mtime 6月 28 23:01
├── 150-linux_5.9.patch                                             文件 431 字节 mtime 6月 28 23:01
├── 200-fix-elapsed-time.patch                                      文件 5410 字节 mtime 6月 28 23:01
├── 201-fix-compilation-warning-fallthrough.patch                   文件 1304 字节 mtime 6月 28 23:01
├── 202-g997_danube-dynamically-allocate-hlogdata.patch             文件 2739 字节 mtime 6月 28 23:01
├── 203-g997_danube-fix-compilation-warning.patch                   文件 1171 字节 mtime 6月 28 23:01
├── 400-kernel-6.1.patch                                            文件 539 字节 mtime 6月 28 23:01
└── 410-kernel-6.6.patch                                            文件 881 字节 mtime 6月 28 23:01
```

**lantiq/ltq-adsl-fw/**（叶子包，1 文件）：

```
package/kernel/lantiq/ltq-adsl-fw/
└── Makefile                          文件 2082 字节 mtime 6月 28 23:01
```

**lantiq/ltq-adsl-mei/**（直接文件 1＋子树 1 目录节点 3 文件）：

```
package/kernel/lantiq/ltq-adsl-mei/
├── Makefile                          文件 1327 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/lantiq/ltq-adsl-mei/src/
├── drv_mei_cpe.c                     文件 80825 字节 mtime 6月 28 23:01
├── ifxmips_mei_interface.h           文件 22359 字节 mtime 6月 28 23:01
└── Makefile                          文件 319 字节 mtime 6月 28 23:01
```

**lantiq/ltq-atm/**（直接文件 1＋子树 2 目录节点 24 文件）：

```
package/kernel/lantiq/ltq-atm/
├── Makefile                          文件 1576 字节 mtime 6月 28 23:01
├── patches/                          目录——叶子，见下
└── src/                              目录——叶子，见下
```

```
package/kernel/lantiq/ltq-atm/patches/
└── 100-ltq_atm-fix-compillation-warning.patch                      文件 437 字节 mtime 6月 28 23:01
```

```
package/kernel/lantiq/ltq-atm/src/
├── ifxmips_atm_amazon_se.c           文件 8493 字节 mtime 6月 28 23:01
├── ifxmips_atm_ar9.c                 文件 5730 字节 mtime 6月 28 23:01
├── ifxmips_atm_core.h                文件 7825 字节 mtime 6月 28 23:01
├── ifxmips_atm_danube.c              文件 6404 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_amazon_se.h        文件 41357 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_ar9.h              文件 39576 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_ar9_retx.h         文件 58046 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_danube.h           文件 40915 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_danube_retx.h      文件 58099 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_regs_amazon_se.h   文件 3307 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_regs_ar9.h         文件 9378 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_regs_common.h      文件 17785 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_regs_danube.h      文件 3167 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_regs_vr9.h         文件 3036 字节 mtime 6月 28 23:01
├── ifxmips_atm_fw_vr9.h              文件 39509 字节 mtime 6月 28 23:01
├── ifxmips_atm_ppe_amazon_se.h       文件 5060 字节 mtime 6月 28 23:01
├── ifxmips_atm_ppe_ar9.h             文件 10703 字节 mtime 6月 28 23:01
├── ifxmips_atm_ppe_common.h          文件 13371 字节 mtime 6月 28 23:01
├── ifxmips_atm_ppe_danube.h          文件 6036 字节 mtime 6月 28 23:01
├── ifxmips_atm_ppe_vr9.h             文件 10881 字节 mtime 6月 28 23:01
├── ifxmips_atm_vr9.c                 文件 5107 字节 mtime 6月 28 23:01
├── ltq_atm.c                         文件 57222 字节 mtime 6月 28 23:01
└── Makefile                          文件 582 字节 mtime 6月 28 23:01
```

**lantiq/ltq-deu/**（直接文件 1＋子树 1 目录节点 22 文件）：

```
package/kernel/lantiq/ltq-deu/
├── Makefile                          文件 1318 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/lantiq/ltq-deu/src/
├── ifxmips_aes.c                     文件 70314 字节 mtime 6月 28 23:01
├── ifxmips_arc4.c                    文件 12766 字节 mtime 6月 28 23:01
├── ifxmips_async_aes.c               文件 37452 字节 mtime 6月 28 23:01
├── ifxmips_async_des.c               文件 30891 字节 mtime 6月 28 23:01
├── ifxmips_des.c                     文件 28018 字节 mtime 6月 28 23:01
├── ifxmips_deu_ar9.c                 文件 3359 字节 mtime 6月 28 23:01
├── ifxmips_deu_ar9.h                 文件 6432 字节 mtime 6月 28 23:01
├── ifxmips_deu.c                     文件 5275 字节 mtime 6月 28 23:01
├── ifxmips_deu_danube.c              文件 4386 字节 mtime 6月 28 23:01
├── ifxmips_deu_danube.h              文件 5566 字节 mtime 6月 28 23:01
├── ifxmips_deu_dma.c                 文件 1241 字节 mtime 6月 28 23:01
├── ifxmips_deu_dma.h                 文件 2153 字节 mtime 6月 28 23:01
├── ifxmips_deu.h                     文件 7041 字节 mtime 6月 28 23:01
├── ifxmips_deu_vr9.c                 文件 3567 字节 mtime 6月 28 23:01
├── ifxmips_deu_vr9.h                 文件 6721 字节 mtime 6月 28 23:01
├── ifxmips_md5.c                     文件 7862 字节 mtime 6月 28 23:01
├── ifxmips_md5_hmac.c                文件 12638 字节 mtime 6月 28 23:01
├── ifxmips_sha1.c                    文件 7882 字节 mtime 6月 28 23:01
├── ifxmips_sha1_hmac.c               文件 13029 字节 mtime 6月 28 23:01
├── ifxmips_tcrypt.h                  文件 2542 字节 mtime 6月 28 23:01
├── internal.h                        文件 3950 字节 mtime 6月 28 23:01
└── Makefile                          文件 1305 字节 mtime 6月 28 23:01
```

**lantiq/ltq-ifxos/**（直接文件 1＋子树 1 目录节点 4 文件）：

```
package/kernel/lantiq/ltq-ifxos/
├── Makefile                          文件 1549 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-ifxos/patches/
├── 001-warnings.patch                                              文件 406 字节 mtime 6月 28 23:01
├── 002-fix-compile.patch                                           文件 1017 字节 mtime 6月 28 23:01
├── 020-no-O3.patch                                                 文件 315 字节 mtime 6月 28 23:01
└── 100-compat.patch                                                文件 3002 字节 mtime 6月 28 23:01
```

**lantiq/ltq-ptm/**（直接文件 1＋子树 2 目录节点 28 文件）：

```
package/kernel/lantiq/ltq-ptm/
├── Makefile                          文件 1570 字节 mtime 6月 28 23:01
├── patches/                          目录——叶子，见下
└── src/                              目录——叶子，见下
```

```
package/kernel/lantiq/ltq-ptm/patches/
├── 100-fix-compilation-warning-debugfs.patch                       文件 1253 字节 mtime 6月 28 23:01
└── 101-fix-more-compilation-warning-debugfs.patch                  文件 1381 字节 mtime 6月 28 23:01
```

```
package/kernel/lantiq/ltq-ptm/src/
├── ifxmips_ptm_adsl.c                文件 51871 字节 mtime 6月 28 23:01
├── ifxmips_ptm_adsl.h                文件 4039 字节 mtime 6月 28 23:01
├── ifxmips_ptm_amazon_se.c           文件 8246 字节 mtime 6月 28 23:01
├── ifxmips_ptm_ar9.c                 文件 10956 字节 mtime 6月 28 23:01
├── ifxmips_ptm_common.h              文件 3299 字节 mtime 6月 28 23:01
├── ifxmips_ptm_danube.c              文件 7996 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_amazon_se.h        文件 46316 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_ar9.h              文件 44423 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_danube.h           文件 45976 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_regs_adsl.h        文件 8266 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_regs_amazon_se.h   文件 2102 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_regs_ar9.h         文件 2072 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_regs_danube.h      文件 2087 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_regs_vdsl.h        文件 12053 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_regs_vr9.h         文件 5552 字节 mtime 6月 28 23:01
├── ifxmips_ptm_fw_vr9.h              文件 43961 字节 mtime 6月 28 23:01
├── ifxmips_ptm_ppe_amazon_se.h       文件 10496 字节 mtime 6月 28 23:01
├── ifxmips_ptm_ppe_ar9.h             文件 11615 字节 mtime 6月 28 23:01
├── ifxmips_ptm_ppe_common.h          文件 12000 字节 mtime 6月 28 23:01
├── ifxmips_ptm_ppe_danube.h          文件 6331 字节 mtime 6月 28 23:01
├── ifxmips_ptm_ppe_vr9.h             文件 11571 字节 mtime 6月 28 23:01
├── ifxmips_ptm_test.c                文件 29472 字节 mtime 6月 28 23:01
├── ifxmips_ptm_vdsl.c                文件 35704 字节 mtime 6月 28 23:01
├── ifxmips_ptm_vdsl.h                文件 3698 字节 mtime 6月 28 23:01
├── ifxmips_ptm_vr9.c                 文件 8434 字节 mtime 6月 28 23:01
└── Makefile                          文件 614 字节 mtime 6月 28 23:01
```

**lantiq/ltq-tapi/**（直接文件 2＋子树 1 目录节点 14 文件）：

```
package/kernel/lantiq/ltq-tapi/
├── Config.in                         文件 2493 字节 mtime 6月 28 23:01
├── Makefile                          文件 2280 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-tapi/patches/
├── 000-portability.patch                                           文件 3323 字节 mtime 6月 28 23:01
├── 010-fix-compile.patch                                           文件 874 字节 mtime 6月 28 23:01
├── 020-not-leak-cflags.patch                                       文件 1072 字节 mtime 6月 28 23:01
├── 100-ifxmips.patch                                               文件 3244 字节 mtime 6月 28 23:01
├── 200-linux-37.patch                                              文件 3807 字节 mtime 6月 28 23:01
├── 300-linux-310.patch                                             文件 294 字节 mtime 6月 28 23:01
├── 400-linux-415.patch                                             文件 1654 字节 mtime 6月 28 23:01
├── 410-custom_pulsedigit_time.patch                                文件 2200 字节 mtime 6月 28 23:01
├── 500-linux-509.patch                                             文件 1928 字节 mtime 6月 28 23:01
├── 510-linux-515.patch                                             文件 531 字节 mtime 6月 28 23:01
├── 600-fix-compilation-warning-switch-fallthrough.patch            文件 4192 字节 mtime 6月 28 23:01
├── 601-fix-compilation-warning-ret-not-handled.patch               文件 482 字节 mtime 6月 28 23:01
├── 610-flush-only-local-workqueue.patch                            文件 437 字节 mtime 6月 28 23:01
└── 611-ifxos-typedef-madness.diff                                  文件 2838 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vdsl-fw/**（直接文件 1＋子树 1 目录节点 8 文件）：

```
package/kernel/lantiq/ltq-vdsl-fw/
├── Makefile                          文件 1049 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vdsl-fw/src/
├── LzmaDecode.c                      文件 15775 字节 mtime 6月 28 23:01
├── LzmaDecode.h                      文件 2694 字节 mtime 6月 28 23:01
├── LzmaTypes.h                       文件 830 字节 mtime 6月 28 23:01
├── LzmaWrapper.c                     文件 5736 字节 mtime 6月 28 23:01
├── LzmaWrapper.h                     文件 1279 字节 mtime 6月 28 23:01
├── Makefile                          文件 204 字节 mtime 6月 28 23:01
├── vdsl_fw_install.sh                文件 1225 字节 mtime 6月 28 23:01（可执行）
└── w921v_fw_cutter.c                 文件 4277 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vdsl-vr11/**（直接文件 1＋子树 1 目录节点 7 文件）：

```
package/kernel/lantiq/ltq-vdsl-vr11/
├── Makefile                          文件 2278 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vdsl-vr11/patches/
├── 001-fix-compile.patch                                           文件 3030 字节 mtime 6月 28 23:01
├── 020-not-leak-cflags.patch                                       文件 860 字节 mtime 6月 28 23:01
├── 100-compat.patch                                                文件 499 字节 mtime 6月 28 23:01
├── 130-support-kernel-6.6.patch                                    文件 3771 字节 mtime 6月 28 23:01
├── 200-fix-elapsed-time.patch                                      文件 5410 字节 mtime 6月 28 23:01
├── 210-fix-us-eftrmin.patch                                        文件 615 字节 mtime 6月 28 23:01
└── 211-fix-compilation-warning-missing-fallthrough.patch           文件 1542 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vdsl-vr11-mei/**（直接文件 1＋子树 1 目录节点 10 文件）：

```
package/kernel/lantiq/ltq-vdsl-vr11-mei/
├── Makefile                          文件 3446 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vdsl-vr11-mei/patches/
├── 001-fix-compile.patch                                           文件 2840 字节 mtime 6月 28 23:01
├── 010-warnings.patch                                              文件 742 字节 mtime 6月 28 23:01
├── 020-not-leak-cflags.patch                                       文件 373 字节 mtime 6月 28 23:01
├── 100-compat.patch                                                文件 617 字节 mtime 6月 28 23:01
├── 101_no-date-time.patch                                          文件 506 字节 mtime 6月 28 23:01
├── 110-reset-g_tx_link_rate-on-showtime-exit.patch                 文件 412 字节 mtime 6月 28 23:01
├── 120-remove-debug-printk.patch                                   文件 388 字节 mtime 6月 28 23:01
├── 121-cpe-api-intern-dynamically-allocate-dump-msg.patch          文件 3144 字节 mtime 6月 28 23:01
├── 122-cp_linux-fix-compilation-warning.patch                      文件 2058 字节 mtime 6月 28 23:01
└── 130-support-kernel-6.6.patch                                    文件 1565 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vdsl-vr9/**（直接文件 1＋子树 1 目录节点 9 文件）：

```
package/kernel/lantiq/ltq-vdsl-vr9/
├── Makefile                          文件 2200 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vdsl-vr9/patches/
├── 001-fix-compile.patch                                           文件 336 字节 mtime 6月 28 23:01
├── 020-not-leak-cflags.patch                                       文件 1632 字节 mtime 6月 28 23:01
├── 100-compat.patch                                                文件 3231 字节 mtime 6月 28 23:01
├── 110-semaphore-lock.patch                                        文件 4418 字节 mtime 6月 28 23:01
├── 200-fix-elapsed-time.patch                                      文件 5409 字节 mtime 6月 28 23:01
├── 210-fix-us-eftrmin.patch                                        文件 615 字节 mtime 6月 28 23:01
├── 300-fix-compilation-warning-fallthrough.patch                   文件 1267 字节 mtime 6月 28 23:01
├── 301-fix-compilation-warning-simple-fix.patch                    文件 4104 字节 mtime 6月 28 23:01
└── 302-kernel-6.6-fixes.patch                                      文件 1930 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vdsl-vr9-mei/**（直接文件 1＋子树 1 目录节点 12 文件）：

```
package/kernel/lantiq/ltq-vdsl-vr9-mei/
├── Makefile                          文件 3131 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vdsl-vr9-mei/patches/
├── 001-fix-compile.patch                                           文件 1304 字节 mtime 6月 28 23:01
├── 010-warnings.patch                                              文件 984 字节 mtime 6月 28 23:01
├── 020-not-leak-cflags.patch                                       文件 1030 字节 mtime 6月 28 23:01
├── 030-no-static-linking.patch                                     文件 1670 字节 mtime 6月 28 23:01
├── 100-compat.patch                                                文件 13527 字节 mtime 6月 28 23:01
├── 101_no-date-time.patch                                          文件 850 字节 mtime 6月 28 23:01
├── 110-reset-g_tx_link_rate-on-showtime-exit.patch                 文件 460 字节 mtime 6月 28 23:01
├── 200-interrupt-lock.patch                                        文件 1289 字节 mtime 6月 28 23:01
├── 300-fix-simple-compilation-warning.patch                        文件 1419 字节 mtime 6月 28 23:01
├── 400-kernel-6.1.patch                                            文件 959 字节 mtime 6月 28 23:01
├── 401-use-unsafe_memcpy-for-intentional-field-spanning-write.patch 文件 498 字节 mtime 6月 28 23:01
└── 402-kernel-6.6-fixes.patch                                      文件 1047 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vectoring/**（直接文件 1＋子树 1 目录节点 4 文件）：

```
package/kernel/lantiq/ltq-vectoring/
├── Makefile                          文件 1829 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vectoring/patches/
├── 001-fix-compile.patch                                           文件 2850 字节 mtime 6月 28 23:01
├── 100-cleanup.patch                                               文件 2088 字节 mtime 6月 28 23:01
├── 200-compat.patch                                                文件 3630 字节 mtime 6月 28 23:01
└── 300-fix-compilation-warning-stack-limit.patch                   文件 1674 字节 mtime 6月 28 23:01
```

**lantiq/ltq-vmmc/**（直接文件 2＋子树 2 目录节点 14 文件）：

```
package/kernel/lantiq/ltq-vmmc/
├── Config.in                         文件 2918 字节 mtime 6月 28 23:01
├── files/                            目录——叶子，见下
├── Makefile                          文件 5820 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/ltq-vmmc/files/
└── vmmc.init                         文件 257 字节 mtime 6月 28 23:01
```

```
package/kernel/lantiq/ltq-vmmc/patches/
├── 000-portability.patch                                           文件 10008 字节 mtime 6月 28 23:01
├── 020-not-leak-cflags.patch                                       文件 889 字节 mtime 6月 28 23:01
├── 100-target.patch                                                文件 26120 字节 mtime 6月 28 23:01
├── 200-compat.patch                                                文件 2453 字节 mtime 6月 28 23:01
├── 400-falcon.patch                                                文件 30067 字节 mtime 6月 28 23:01
├── 500-ar9_vr9.patch                                               文件 11501 字节 mtime 6月 28 23:01
├── 600-fix-compilation-warning-fallthrough.patch                   文件 282 字节 mtime 6月 28 23:01
├── 601-fix-compilation-warning-ret-not-handled.patch               文件 732 字节 mtime 6月 28 23:01
├── 602-fix-compilation-warning-int-conversion.patch                文件 1405 字节 mtime 6月 28 23:01
├── 602-remove-ABS.patch                                            文件 675 字节 mtime 6月 28 23:01
├── 603-fix-signature.patch                                         文件 1402 字节 mtime 6月 28 23:01
├── 604-fix-write-beyond-size-of-field.patch                        文件 2310 字节 mtime 6月 28 23:01
└── 605-get-irqs-from-kernel-in-tree-vmmc-driver.patch              文件 3293 字节 mtime 6月 28 23:01
```

**lantiq/vrx518_ep/**（直接文件 1＋子树 5 目录节点 15 文件）：

```
package/kernel/lantiq/vrx518_ep/
├── Makefile                          文件 1274 字节 mtime 6月 28 23:01
├── patches/                          目录——叶子，见下
└── src/                              目录——直接文件 9＋子目录 include、test，展开见下
```

```
package/kernel/lantiq/vrx518_ep/patches/
├── 100-compat.patch                                                文件 2848 字节 mtime 6月 28 23:01
└── 200-fix-irq-masking.patch                                       文件 1307 字节 mtime 6月 28 23:01
```

```
package/kernel/lantiq/vrx518_ep/src/
├── aca.c                             文件 29874 字节 mtime 6月 28 23:01
├── aca.h                             文件 12779 字节 mtime 6月 28 23:01
├── ep.c                              文件 18096 字节 mtime 6月 28 23:01
├── ep.h                              文件 3979 字节 mtime 6月 28 23:01
├── include/                          目录——无直接文件，子目录 net 展开见下
├── Kconfig                           文件 329 字节 mtime 6月 28 23:01
├── Makefile                          文件 1163 字节 mtime 6月 28 23:01
├── misc.c                            文件 7164 字节 mtime 6月 28 23:01
├── misc.h                            文件 2379 字节 mtime 6月 28 23:01
├── regs.h                            文件 4152 字节 mtime 6月 28 23:01
└── test/                             目录——叶子，见下
```

```
package/kernel/lantiq/vrx518_ep/src/include/net/
└── dc_ep.h                           文件 10800 字节 mtime 6月 28 23:01
```

```
package/kernel/lantiq/vrx518_ep/src/test/
├── ep_test.c                         文件 24039 字节 mtime 6月 28 23:01
├── ep_test.h                         文件 7243 字节 mtime 6月 28 23:01
└── Makefile                          文件 32 字节 mtime 6月 28 23:01
```

**lantiq/vrx518_tc/**（直接文件 1＋子树 1 目录节点 10 文件）：

```
package/kernel/lantiq/vrx518_tc/
├── Makefile                          文件 1855 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/lantiq/vrx518_tc/patches/
├── 100-compat.patch                                                文件 28180 字节 mtime 6月 28 23:01
├── 101-dcdp-atm_tc-drop-extra-qos-classes.patch                    文件 4638 字节 mtime 6月 28 23:01
├── 200-swplat.patch                                                文件 35777 字节 mtime 6月 28 23:01
├── 201-desc-length.patch                                           文件 9820 字节 mtime 6月 28 23:01
├── 202-napi.patch                                                  文件 12463 字节 mtime 6月 28 23:01
├── 203-dbg.patch                                                   文件 3564 字节 mtime 6月 28 23:01
├── 204-dcdp-atm_tc-fix-compilation-warning.patch                   文件 1086 字节 mtime 6月 28 23:01
├── 205-dcdp-ptm_tc-dynamically-alloc-mib.patch                     文件 7900 字节 mtime 6月 28 23:01
├── 206-dcdp-ptm_tc-allow-larger-mtu-to-support-rfc4638.patch       文件 1416 字节 mtime 6月 28 23:01
└── 207-dcdp-atm_tc-fix-crash-on-subif_reg-absence.patch            文件 2697 字节 mtime 6月 28 23:01
```

lantiq 计数核对：17 个子包文件数分项（各子包 `find <子包> -type f | wc -l` 实测）为 ltq-adsl 15、ltq-adsl-fw 1、ltq-adsl-mei 4、ltq-atm 25、ltq-deu 23、ltq-ifxos 5、ltq-ptm 29、ltq-tapi 16、ltq-vdsl-fw 9、ltq-vdsl-vr11 8、ltq-vdsl-vr11-mei 11、ltq-vdsl-vr9 10、ltq-vdsl-vr9-mei 13、ltq-vectoring 5、ltq-vmmc 16、vrx518_ep 16、vrx518_tc 11，合计 217，与 `find package/kernel/lantiq -type f | wc -l`＝217 一致；子树目录节点分项合计 23，加 17 个子包自身＝40，与 `find package/kernel/lantiq -mindepth 1 -type d | wc -l`＝40 一致。

**leds-gca230718/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/leds-gca230718/
├── Makefile                          文件 795 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/leds-gca230718/src/
├── leds-gca230718.c                  文件 7058 字节 mtime 6月 28 23:01
└── Makefile                          文件 26 字节 mtime 6月 28 23:01
```

**leds-ws2812b/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/leds-ws2812b/
├── Makefile                          文件 784 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/leds-ws2812b/src/
├── leds-ws2812b.c                    文件 6734 字节 mtime 6月 28 23:01
└── Makefile                          文件 24 字节 mtime 6月 28 23:01
```

**linux/**（直接文件 1＋子树 2 目录节点 32 文件）：

```
package/kernel/linux/
├── files/                            目录——叶子，见下
├── Makefile                          文件 2025 字节 mtime 6月 28 23:01
└── modules/                          目录——叶子，见下
```

```
package/kernel/linux/files/
├── hotplug-sched-teql.sh             文件 488 字节 mtime 6月 28 23:01
├── sysctl-br-netfilter.conf          文件 275 字节 mtime 6月 28 23:01
├── sysctl-nf-conntrack.conf          文件 501 字节 mtime 6月 28 23:01
└── sysctl-tcp-bbr.conf               文件 158 字节 mtime 6月 28 23:01
```

```
package/kernel/linux/modules/
├── 001-depends.mk                    文件 320 字节 mtime 6月 28 23:01
├── block.mk                          文件 15193 字节 mtime 6月 28 23:01
├── can.mk                            文件 8577 字节 mtime 6月 28 23:01
├── crypto.mk                         文件 35279 字节 mtime 6月 28 23:01
├── firewire.mk                       文件 1899 字节 mtime 6月 28 23:01
├── fs.mk                             文件 16595 字节 mtime 6月 28 23:01
├── gpio.mk                           文件 3832 字节 mtime 6月 28 23:01
├── hwmon.mk                          文件 20582 字节 mtime 6月 28 23:01
├── i2c.mk                            文件 9886 字节 mtime 6月 28 23:01
├── iio.mk                            文件 18506 字节 mtime 6月 28 23:01
├── input.mk                          文件 6406 字节 mtime 6月 28 23:01
├── leds.mk                           文件 8986 字节 mtime 6月 28 23:01
├── lib.mk                            文件 8649 字节 mtime 6月 28 23:01
├── multiplexer.mk                    文件 900 字节 mtime 6月 28 23:01
├── netdevices.mk                     文件 57461 字节 mtime 6月 28 23:01
├── netfilter.mk                      文件 35791 字节 mtime 6月 28 23:01
├── netsupport.mk                     文件 41278 字节 mtime 6月 28 23:01
├── nls.mk                            文件 8856 字节 mtime 6月 28 23:01
├── other.mk                          文件 30369 字节 mtime 6月 28 23:01
├── pcmcia.mk                         文件 2713 字节 mtime 6月 28 23:01
├── rtc.mk                            文件 6796 字节 mtime 6月 28 23:01
├── sound.mk                          文件 16207 字节 mtime 6月 28 23:01
├── spi.mk                            文件 2761 字节 mtime 6月 28 23:01
├── usb.mk                            文件 52989 字节 mtime 6月 28 23:01
├── video.mk                          文件 41929 字节 mtime 6月 28 23:01
├── virt.mk                           文件 3876 字节 mtime 6月 28 23:01
├── w1.mk                             文件 4312 字节 mtime 6月 28 23:01
└── wpan.mk                           文件 4312 字节 mtime 6月 28 23:01
```

**mac80211/**（直接文件 7＋子树 15 目录节点 190 文件）：

```
package/kernel/mac80211/
├── ath.mk                            文件 15377 字节 mtime 6月 28 23:01
├── broadcom.mk                       文件 15632 字节 mtime 6月 28 23:01
├── intel.mk                          文件 2516 字节 mtime 6月 28 23:01
├── Makefile                          文件 12670 字节 mtime 6月 28 23:01
├── marvell.mk                        文件 1901 字节 mtime 6月 28 23:01
├── patches/                          目录——13 个子目录全部为叶子，展开见下
├── ralink.mk                         文件 5143 字节 mtime 6月 28 23:01
├── realtek.mk                        文件 20332 字节 mtime 6月 28 23:01
└── scripts/                          目录——叶子，见下
```

```
package/kernel/mac80211/scripts/
└── import-backports.sh               文件 1713 字节 mtime 6月 28 23:01（可执行）
```

```
package/kernel/mac80211/patches/ath/
├── 070-ath_common_config.patch                                     文件 217 字节 mtime 6月 28 23:01
├── 400-ath_move_debug_code.patch                                   文件 891 字节 mtime 6月 28 23:01
├── 402-ath_regd_optional.patch                                     文件 2399 字节 mtime 6月 28 23:01
├── 403-world_regd_fixup.patch                                      文件 2095 字节 mtime 6月 28 23:01
├── 404-regd_no_assoc_hints.patch                                   文件 614 字节 mtime 6月 28 23:01
├── 405-ath_regd_us.patch                                           文件 947 字节 mtime 6月 28 23:01
├── 406-ath_relax_default_regd.patch                                文件 1322 字节 mtime 6月 28 23:01
└── 431-add_platform_eeprom_support_to_ath5k.patch                  文件 1373 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/ath10k/
├── 080-ath10k_thermal_config.patch                                 文件 1630 字节 mtime 6月 28 23:01
├── 921-ath10k_init_devices_synchronously.patch                     文件 1203 字节 mtime 6月 28 23:01
├── 930-ath10k_add_tpt_led_trigger.patch                            文件 1276 字节 mtime 6月 28 23:01
├── 975-ath10k-use-tpt-trigger-by-default.patch                     文件 1859 字节 mtime 6月 28 23:01
├── 981-ath10k-adjust-tx-power-reduction-for-US-regulatory-d.patch  文件 3739 字节 mtime 6月 28 23:01
├── 982-ath10k-disable-caldata-prefetch-for-sdio-bus.patch          文件 833 字节 mtime 6月 28 23:01
├── 983-ath10k-allow-vht-on-2g.patch                                文件 411 字节 mtime 6月 28 23:01
├── 984-ath10k-Try-to-get-mac-address-from-dts.patch                文件 1347 字节 mtime 6月 28 23:01
├── 988-ath10k-always-use-mac80211-loss-detection.patch             文件 1116 字节 mtime 6月 28 23:01
└── 990-ath10k-small-buffers.patch                                  文件 1672 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/ath11k/
├── 001-wifi-ath11k-Fix-DMA-buffer-allocation-to-resolve-SWIOTLB-issues.patch 文件 3453 字节 mtime 6月 28 23:01
├── 002-wifi-ath11k-use-dma-alloc-noncoherent-for-rx-tid-buffer-allocation.patch 文件 8610 字节 mtime 6月 28 23:01
├── 0906-wifi-ath11k-disable-coldboot-for-ipq6018.patch             文件 879 字节 mtime 6月 28 23:01
├── 100-wifi-ath11k-use-unique-QRTR-instance-ID.patch               文件 5451 字节 mtime 6月 28 23:01
├── 900-ath11k-control-thermal-support-via-symbol.patch             文件 2418 字节 mtime 6月 28 23:01
├── 903-ath11k-support-setting-FW-memory-mode-via-DT.patch          文件 2528 字节 mtime 6月 28 23:01
├── 905-ath11k-remove-intersection-support-for-regulatory-ru.patch  文件 11340 字节 mtime 6月 28 23:01
├── 940-ath11k-Revert-clear-the-keys-properly-when-DISABLE_K.patch  文件 1914 字节 mtime 6月 28 23:01
├── 983-ath11k-Enable-VHT-for-2G.patch                              文件 1429 字节 mtime 6月 28 23:01
└── 984-ath11k-workaround-for-memory-leak.patch                     文件 396 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/ath12k/
├── 001-wifi-ath12k-add-11d-scan-offload-support-and-handle-country-code-for-WCN7850.patch 文件 29581 字节 mtime 6月 28 23:01
└── 100-ath12k-prevent-ltssm-startup-crash.patch                    文件 497 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/ath5k/
├── 201-ath5k-WAR-for-AR71xx-PCI-bug.patch                          文件 1309 字节 mtime 6月 28 23:01
├── 411-ath5k_allow_adhoc_and_ap.patch                              文件 1836 字节 mtime 6月 28 23:01
├── 420-ath5k_disable_fast_cc.patch                                 文件 476 字节 mtime 6月 28 23:01
├── 430-add_ath5k_platform.patch                                    文件 1263 字节 mtime 6月 28 23:01
└── 440-ath5k_channel_bw_debugfs.patch                              文件 3992 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/ath9k/
├── 350-ath9k_hw-reset-AHB-WMAC-interface-on-AR91xx.patch           文件 602 字节 mtime 6月 28 23:01
├── 351-ath9k_hw-issue-external-reset-for-QCA955x.patch             文件 3165 字节 mtime 6月 28 23:01
├── 354-ath9k-force-rx_clear-when-disabling-rx.patch                文件 1120 字节 mtime 6月 28 23:01
├── 356-Revert-ath9k-interpret-requested-txpower-in-EIRP-dom.patch  文件 1184 字节 mtime 6月 28 23:01
├── 365-ath9k-adjust-tx-power-reduction-for-US-regulatory-do.patch  文件 761 字节 mtime 6月 28 23:01
├── 401-ath9k_blink_default.patch                                   文件 432 字节 mtime 6月 28 23:01
├── 410-ath9k_allow_adhoc_and_ap.patch                              文件 368 字节 mtime 6月 28 23:01
├── 450-ath9k-enabled-MFP-capability-unconditionally.patch          文件 1307 字节 mtime 6月 28 23:01
├── 500-ath9k_eeprom_debugfs.patch                                  文件 2758 字节 mtime 6月 28 23:01
├── 501-ath9k_ahb_init.patch                                        文件 686 字节 mtime 6月 28 23:01
├── 510-ath9k_intr_mitigation_tweak.patch                           文件 507 字节 mtime 6月 28 23:01
├── 511-ath9k_reduce_rxbuf.patch                                    文件 374 字节 mtime 6月 28 23:01
├── 512-ath9k_channelbw_debugfs.patch                               文件 6074 字节 mtime 6月 28 23:01
├── 513-ath9k_add_pci_ids.patch                                     文件 932 字节 mtime 6月 28 23:01
├── 530-ath9k_extra_leds.patch                                      文件 7166 字节 mtime 6月 28 23:01
├── 531-ath9k_extra_platform_leds.patch                             文件 1396 字节 mtime 6月 28 23:01
├── 540-ath9k_reduce_ani_interval.patch                             文件 354 字节 mtime 6月 28 23:01
├── 542-ath9k_debugfs_diag.patch                                    文件 3959 字节 mtime 6月 28 23:01
├── 543-ath9k_entropy_from_adc.patch                                文件 6042 字节 mtime 6月 28 23:01
├── 544-ath9k-ar933x-usb-hang-workaround.patch                      文件 2095 字节 mtime 6月 28 23:01
├── 545-ath9k_ani_ws_detect.patch                                   文件 5452 字节 mtime 6月 28 23:01
├── 547-ath9k_led_defstate_fix.patch                                文件 1068 字节 mtime 6月 28 23:01
├── 548-ath9k_enable_gpio_chip.patch                                文件 6368 字节 mtime 6月 28 23:01
├── 549-ath9k_enable_gpio_buttons.patch                             文件 3355 字节 mtime 6月 28 23:01
├── 551-ath9k_ubnt_uap_plus_hsr.patch                               文件 11590 字节 mtime 6月 28 23:01
├── 552-ath9k-ahb_of.patch                                          文件 7082 字节 mtime 6月 28 23:01
└── 553-ath9k_of_gpio_mask.patch                                    文件 637 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/brcm/
├── 040-brcmutil_option.patch                                       文件 281 字节 mtime 6月 28 23:01
├── 060-v6.13-wifi-brcmfmac-Add-optional-lpo-clock-enable-support.patch 文件 8680 字节 mtime 6月 28 23:01
├── 061-v6.13-wifi-brcmfmac-add-flag-for-random-seed-during-firmware.patch 文件 6501 字节 mtime 6月 28 23:01
├── 810-b43-gpio-mask-module-option.patch                           文件 1401 字节 mtime 6月 28 23:01
├── 811-b43_no_pio.patch                                            文件 2277 字节 mtime 6月 28 23:01
├── 812-b43-add-antenna-control.patch                               文件 4221 字节 mtime 6月 28 23:01
├── 813-b43-reduce-number-of-RX-slots.patch                         文件 436 字节 mtime 6月 28 23:01
├── 814-b43-only-use-gpio-0-1-for-led.patch                         文件 695 字节 mtime 6月 28 23:01
├── 815-b43-always-take-overlapping-devs.patch                      文件 560 字节 mtime 6月 28 23:01
├── 850-brcmsmac-remove-extra-regulation-restriction.patch          文件 1217 字节 mtime 6月 28 23:01
├── 860-brcmfmac-workaround-bug-with-some-inconsistent-BSSes.patch  文件 1878 字节 mtime 6月 28 23:01
├── 861-brcmfmac-add-in-driver-tables-with-country-codes.patch      文件 1779 字节 mtime 6月 28 23:01
├── 870-01-rpi-6.12-brcmfmac-adds-support-for-BCM43341-wifi.patch   文件 1395 字节 mtime 6月 28 23:01
├── 870-02-rpi-6.12-brcmfmac-Prefer-a-ccode-from-OTP-over-nvram-file.patch 文件 3987 字节 mtime 6月 28 23:01
├── 870-03-rpi-6.12-brcmfmac-Increase-power-saving-delay-to-2s.patch 文件 955 字节 mtime 6月 28 23:01
├── 870-04-rpi-6.12-brcmfmac-non-upstream-support-DS1-exit-firmware-re-download.patch 文件 23291 字节 mtime 6月 28 23:01
├── 870-05-rpi-6.12-brcmfmac-Fix-interoperating-DPP-and-other-encryption.patch 文件 4626 字节 mtime 6月 28 23:01
├── 870-06-rpi-6.12-brcmfmac-Include-modinfo-for-43456-CLM-blob.patch 文件 1078 字节 mtime 6月 28 23:01
└── 871-brcmfmac-disable-dump_survey-on-bcm2835.patch               文件 1207 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/build/
├── 000-fix_kconfig.patch                                           文件 633 字节 mtime 6月 28 23:01
├── 001-fix_build.patch                                             文件 5744 字节 mtime 6月 28 23:01
├── 002-change_allconfig.patch                                      文件 1651 字节 mtime 6月 28 23:01
├── 003-remove_bogus_modparams.patch                                文件 1188 字节 mtime 6月 28 23:01
├── 004-fix-kconf-compiling.patch                                   文件 1097 字节 mtime 6月 28 23:01
├── 005-fix-kconf-warnings.patch                                    文件 2433 字节 mtime 6月 28 23:01
├── 012-kernel_build_check.patch                                    文件 210 字节 mtime 6月 28 23:01
├── 100-backports-drop-QRTR-and-MHI.patch                           文件 2477 字节 mtime 6月 28 23:01
├── 140-trace_backport.patch                                        文件 16492 字节 mtime 6月 28 23:01
├── 150-ath_iommu_paging_domain_revert.patch                        文件 961 字节 mtime 6月 28 23:01
├── 200-iwlwifi_thermal_backport.patch                              文件 1387 字节 mtime 6月 28 23:01
├── 210-wireless_netns_local_backport.patch                         文件 1151 字节 mtime 6月 28 23:01
├── 220-brcmfmac_usb_driver_backport.patch                          文件 422 字节 mtime 6月 28 23:01
├── 230-fix-init_vqs-build-error-on-kernel-6.6.patch                文件 991 字节 mtime 6月 28 23:01
└── 300-backports-handle-genlmsg_multicast_allns-upstream-ba.patch  文件 3913 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/mt7601u/
├── 001-wifi-mt7601u-update-firmware-path.patch                     文件 2000 字节 mtime 6月 28 23:01
└── 100-w1fi-mt7601u-Add-AP-mode-support.patch                      文件 1444 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/mwl/
├── 700-mwl8k-missing-pci-id-for-WNR854T.patch                      文件 513 字节 mtime 6月 28 23:01
├── 801-libertas-configure-sysfs-links.patch                        文件 579 字节 mtime 6月 28 23:01
├── 802-libertas-set-wireless-macaddr.patch                         文件 435 字节 mtime 6月 28 23:01
├── 900-mwifiex-increase-the-global-limit-up-to-4-SSID.patch        文件 1462 字节 mtime 6月 28 23:01
├── 940-mwl8k_init_devices_synchronously.patch                      文件 509 字节 mtime 6月 28 23:01
└── 950-mwifiex-Print-stringified-name-of-command-in-error-l.patch  文件 8610 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/rt2x00/
├── 100-rt2x00_options.patch                                        文件 903 字节 mtime 6月 28 23:01
├── 501-rt2x00-allow-to-build-rt2800soc-module-for-RT3883.patch     文件 1010 字节 mtime 6月 28 23:01
├── 601-rt2x00-introduce-rt2x00_platform_h.patch                    文件 804 字节 mtime 6月 28 23:01
├── 602-01-wifi-rt2x00-Add-support-for-loading-EEPROM-from-user.patch 文件 6896 字节 mtime 6月 28 23:01
├── 602-02-wifi-rt2x00-Add-option-to-pass-EEPROM-file-name-from.patch 文件 1214 字节 mtime 6月 28 23:01
├── 602-03-wifi-rt2x00-Add-support-for-loading-EEPROM-from-MTD.patch 文件 2984 字节 mtime 6月 28 23:01
├── 602-04-wifi-rt2x00-Support-EEPROM-swap-binding.patch            文件 1291 字节 mtime 6月 28 23:01
├── 602-05-wifi-rt2x00-support-loading-eeprom-from-NVMEM-cells.patch 文件 2476 字节 mtime 6月 28 23:01
├── 603-wifi-rt2x00-Add-support-for-loading-EEPROM-from-devicetree-embedded-data.patch 文件 3167 字节 mtime 6月 28 23:01
├── 606-rt2x00-allow_disabling_bands_through_platform_data.patch    文件 1339 字节 mtime 6月 28 23:01
├── 607-rt2x00-add_platform_data_mac_addr.patch                     文件 764 字节 mtime 6月 28 23:01
├── 608-rt2x00-allow_disabling_bands_through_dts.patch              文件 766 字节 mtime 6月 28 23:01
├── 609-rt2x00-make-wmac-loadable-via-OF-on-rt288x-305x-SoC.patch   文件 1070 字节 mtime 6月 28 23:01
├── 610-rt2x00-change-led-polarity-from-OF.patch                    文件 1313 字节 mtime 6月 28 23:01
├── 611-rt2x00-add-AP+STA-support.patch                             文件 469 字节 mtime 6月 28 23:01
├── 620-01-rt2x00-respect-rt2800-hardware-TX-queue-index.patch      文件 9141 字节 mtime 6月 28 23:01
├── 620-02-rt2x00-increase-the-watchdog-sampling-frequency.patch    文件 2567 字节 mtime 6月 28 23:01
├── 621-01-rt2x00-always-calibrate-MT7620-when-switching-channe.patch 文件 2663 字节 mtime 6月 28 23:01
├── 621-02-rt2x00-rework-link-tuner-for-MT7620.patch                文件 1654 字节 mtime 6月 28 23:01
├── 621-03-rt2x00-correct-MT7620-SDM-mode-register-value.patch      文件 987 字节 mtime 6月 28 23:01
├── 621-04-rt2x00-fix-register-operation-on-RXIQ-calibration.patch  文件 2235 字节 mtime 6月 28 23:01
├── 622-01-rt2x00-fix-RFCSR-register-init-values-for-RT5592.patch   文件 8633 字节 mtime 6月 28 23:01
├── 622-02-rt2x00-fix-BBP-register-init-values-for-RT5592.patch     文件 4786 字节 mtime 6月 28 23:01
├── 994-rt2x00-import-support-for-external-LNA-on-MT7620.patch      文件 3971 字节 mtime 6月 28 23:01
├── 995-rt2x00-mt7620-introduce-accessors-for-CHIP_VER-register.patch 文件 4646 字节 mtime 6月 28 23:01
└── 996-rt2x00-mt7620-differentiate-based-on-SoC-CHIP_VER.patch     文件 18010 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/rtl/
├── 017-v6.13-wifi-rtw88-Constify-some-arrays-and-structs.patch     文件 12850 字节 mtime 6月 28 23:01
├── 019-v6.13-wifi-rtw88-Parse-the-RX-descriptor-with-a-single-fun.patch 文件 21433 字节 mtime 6月 28 23:01
├── 022-v6.13-wifi-rtw88-Refactor-looping-in-rtw_phy_store_tx_powe.patch 文件 1284 字节 mtime 6月 28 23:01
├── 023-v6.13-wifi-rtw88-Report-the-signal-strength-only-if-it-s-k.patch 文件 1516 字节 mtime 6月 28 23:01
├── 024-v6.13-wifi-rtw88-Add-some-definitions-for-RTL8821AU-RTL881.patch 文件 14857 字节 mtime 6月 28 23:01
├── 025-v6.13-wifi-rtw88-Dump-the-HW-features-only-for-some-chips.patch 文件 3429 字节 mtime 6月 28 23:01
├── 026-v6.13-wifi-rtw88-Allow-different-C2H-RA-report-sizes.patch  文件 6184 字节 mtime 6月 28 23:01
├── 027-v6.13-wifi-rtw88-Extend-the-init-table-parsing-for-RTL8812.patch 文件 4869 字节 mtime 6月 28 23:01
├── 028-v6.13-wifi-rtw88-Allow-rtw_chip_info.ltecoex_addr-to-be-NU.patch 文件 2144 字节 mtime 6月 28 23:01
├── 029-v6.13-wifi-rtw88-Let-each-driver-control-the-power-on-off-.patch 文件 9275 字节 mtime 6月 28 23:01
├── 030-v6.13-wifi-rtw88-Enable-data-rate-fallback-for-older-chips.patch 文件 8128 字节 mtime 6月 28 23:01
├── 031-v6.13-wifi-rtw88-Make-txagc_remnant_ofdm-an-array.patch     文件 3391 字节 mtime 6月 28 23:01
├── 032-v6.13-wifi-rtw88-Support-TX-page-sizes-bigger-than-128.patch 文件 4345 字节 mtime 6月 28 23:01
├── 033-v6.13-wifi-rtw88-Move-pwr_track_tbl-to-struct-rtw_rfe_def.patch 文件 11484 字节 mtime 6月 28 23:01
├── 034-v6.13-wifi-rtw88-usb-Set-pkt_info.ls-for-the-reserved-page.patch 文件 1056 字节 mtime 6月 28 23:01
├── 035-v6.13-wifi-rtw88-Detect-beacon-loss-with-chips-other-than-.patch 文件 2552 字节 mtime 6月 28 23:01
├── 036-v6.13-wifi-rtw88-coex-Support-chips-without-a-scoreboard.patch 文件 2397 字节 mtime 6月 28 23:01
├── 037-v6.13-wifi-rtw88-8821a-Regularly-ask-for-BT-info-updates.patch 文件 2678 字节 mtime 6月 28 23:01
├── 038-v6.13-wifi-rtw88-8812a-Mitigate-beacon-loss.patch           文件 1435 字节 mtime 6月 28 23:01
├── 039-v6.13-wifi-rtw88-Add-rtw8812a_table.-c-h.patch              文件 73642 字节 mtime 6月 28 23:01
├── 040-v6.13-wifi-rtw88-Add-rtw8821a_table.-c-h.patch              文件 60910 字节 mtime 6月 28 23:01
├── 041-v6.13-wifi-rtw88-Add-rtw88xxa.-c-h.patch                    文件 64940 字节 mtime 6月 28 23:01
├── 042-v6.13-wifi-rtw88-Add-rtw8821a.-c-h.patch                    文件 38033 字节 mtime 6月 28 23:01
├── 043-v6.13-wifi-rtw88-Add-rtw8812a.-c-h.patch                    文件 35673 字节 mtime 6月 28 23:01
├── 044-v6.13-wifi-rtw88-Add-rtw8821au.c-and-rtw8812au.c.patch      文件 2686 字节 mtime 6月 28 23:01
├── 045-v6.13-wifi-rtw88-Enable-the-new-RTL8821AU-RTL8812AU-driver.patch 文件 4413 字节 mtime 6月 28 23:01
├── 046-wifi-rtw88-8821au-Add-additional-devices-to-the-USB_.patch  文件 4599 字节 mtime 6月 28 23:01
├── 047-wifi-rtw88-8812au-Add-more-device-IDs.patch                 文件 5629 字节 mtime 6月 28 23:01
├── 048-wifi-rtw88-usb-Support-USB-3-with-RTL8812AU.patch           文件 2212 字节 mtime 6月 28 23:01
├── 049-wifi-rtw88-usb-Enable-RX-aggregation-for-8821au-8812.patch  文件 2100 字节 mtime 6月 28 23:01
├── 050-wifi-rtlwifi-rtl8821ae-phy-restore-removed-code-to-f.patch  文件 1206 字节 mtime 6月 28 23:01
└── 051-wifi-rtw88-Add-additional-USB-IDs-for-RTL8812BU.patch       文件 1497 字节 mtime 6月 28 23:01
```

```
package/kernel/mac80211/patches/subsys/
├── 110-mac80211_keep_keys_on_stop_ap.patch                         文件 687 字节 mtime 6月 28 23:01
├── 120-cfg80211_allow_perm_addr_change.patch                       文件 1562 字节 mtime 6月 28 23:01
├── 130-disable_auto_vif.patch                                      文件 807 字节 mtime 6月 28 23:01
├── 210-ap_scan.patch                                               文件 545 字节 mtime 6月 28 23:01
├── 220-allow-ibss-mixed.patch                                      文件 1442 字节 mtime 6月 28 23:01
├── 230-avoid-crashing-missing-band.patch                           文件 1012 字节 mtime 6月 28 23:01
├── 301-mac80211-sta-randomize-BA-session-dialog-token-alloc.patch  文件 1616 字节 mtime 6月 28 23:01
├── 302-mac80211-minstrel_ht-fix-MINSTREL_FRAC-macro.patch          文件 687 字节 mtime 6月 28 23:01
├── 303-mac80211-minstrel_ht-reduce-fluctuations-in-rate-pro.patch  文件 1214 字节 mtime 6月 28 23:01
├── 304-mac80211-minstrel_ht-rework-rate-downgrade-code-and-.patch  文件 5268 字节 mtime 6月 28 23:01
├── 305-mac80211-increase-quantum-for-airtime-scheduler.patch       文件 1831 字节 mtime 6月 28 23:01
├── 310-cfg80211-allow-grace-period-for-DFS-available-after-.patch  文件 4659 字节 mtime 6月 28 23:01
├── 320-mac80211-add-AQL-support-for-broadcast-packets.patch        文件 8944 字节 mtime 6月 28 23:01
├── 330-wifi-cfg80211-add-option-for-vif-allowed-radios.patch       文件 9563 字节 mtime 6月 28 23:01
├── 331-wifi-mac80211-use-vif-radio-mask-to-limit-ibss-scan-.patch  文件 2213 字节 mtime 6月 28 23:01
├── 332-wifi-mac80211-use-vif-radio-mask-to-limit-chanctx-an.patch  文件 1824 字节 mtime 6月 28 23:01
├── 333-wifi-mac80211-remove-status-ampdu_delimiter_crc.patch       文件 2652 字节 mtime 6月 28 23:01
├── 334-wifi-cfg80211-pass-net_device-to-.set_monitor_channel.patch 文件 5315 字节 mtime 6月 28 23:01
├── 335-wifi-mac80211-add-flag-to-opt-out-of-virtual-monitor.patch  文件 11475 字节 mtime 6月 28 23:01
├── 336-wifi-cfg80211-add-monitor-SKIP_TX-flag.patch                文件 2122 字节 mtime 6月 28 23:01
├── 337-wifi-mac80211-add-support-for-the-monitor-SKIP_TX-fl.patch  文件 1787 字节 mtime 6月 28 23:01
├── 338-wifi-mac80211-refactor-ieee80211_rx_monitor.patch           文件 2533 字节 mtime 6月 28 23:01
├── 339-wifi-mac80211-filter-on-monitor-interfaces-based-on-.patch  文件 947 字节 mtime 6月 28 23:01
├── 340-wifi-cfg80211-report-per-wiphy-radio-antenna-mask.patch     文件 2343 字节 mtime 6月 28 23:01
├── 341-wifi-mac80211-fix-vif-addr-when-switching-from-monit.patch  文件 2424 字节 mtime 6月 28 23:01
├── 400-v6.16-wifi-mac80211-do-not-offer-a-mesh-path-if-forwarding.patch 文件 1862 字节 mtime 6月 28 23:01
└── 600-mac80211-allow-vht-on-2g.patch                              文件 1268 字节 mtime 6月 28 23:01
```

mac80211 计数核对：patches 13 个子目录文件数分项（各目录 `ls -la | cat -n` 条目数与全块 find 计数闭合）为 ath 8、ath10k 10、ath11k 10、ath12k 2、ath5k 5、ath9k 27、brcm 19、build 15、mt7601u 2、mwl 6、rt2x00 26、rtl 32、subsys 27，合计 189；加包层直接文件 7＋scripts 1＝197，与 `find package/kernel/mac80211 -type f | wc -l`＝197 一致；子树目录节点 patches＋其下 13＋scripts＝15，与 `find package/kernel/mac80211 -mindepth 1 -type d | wc -l`＝15 一致。

**mt7621-qtn-rgmii/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/mt7621-qtn-rgmii/
├── Makefile                          文件 1214 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/mt7621-qtn-rgmii/src/
├── Makefile                          文件 28 字节 mtime 6月 28 23:01
└── mt7621-qtn-rgmii.c                文件 1218 字节 mtime 6月 28 23:01
```

**mwlwifi/**（直接文件 1＋子树 1 目录节点 7 文件）：

```
package/kernel/mwlwifi/
├── Makefile                          文件 2939 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/mwlwifi/patches/
├── 001-disable-AMSDU.patch                                         文件 351 字节 mtime 6月 28 23:01
├── 001-Simplify-coredump-memcpy-in-mwl_fwcmd_get_fw_core_dump.patch 文件 1580 字节 mtime 6月 28 23:01
├── 002-Correctly-use-PTR_ERR-in-pcie_bf_mimo_ctrl_decode.patch     文件 1233 字节 mtime 6月 28 23:01
├── 003-Use-zu-and-zd-for-ssize_t-and-size_t.patch                  文件 1169 字节 mtime 6月 28 23:01
├── 004-Fix-debugfs-compilation-warning-in-mwl_debugfs_info_read.patch 文件 1903 字节 mtime 6月 28 23:01
├── 005-Use-BUILD_BUG_ON.patch                                      文件 1049 字节 mtime 6月 28 23:01
└── 020-mac80211_update.patch                                       文件 19009 字节 mtime 6月 28 23:01
```

**nat46/**（叶子包，1 文件）：

```
package/kernel/nat46/
└── Makefile                          文件 960 字节 mtime 6月 28 23:01
```

**qca-nss-dp/**（直接文件 1＋子树 1 目录节点 15 文件）：

```
package/kernel/qca-nss-dp/
├── Makefile                          文件 1449 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/qca-nss-dp/patches/
├── 0001-nss-dp-Drop-_nocache-variants-of-ioremap.patch             文件 1914 字节 mtime 6月 28 23:01
├── 0002-edma_tx_rx-support-newer-kernels-time-stamping-API.patch   文件 1578 字节 mtime 6月 28 23:01
├── 0003-EDMA-Fix-NAPI-packet-counting.patch                        文件 1015 字节 mtime 6月 28 23:01
├── 0004-EDMA-Use-NAPI_POLL_WEIGHT-as-NAPI-weight.patch             文件 1533 字节 mtime 6月 28 23:01
├── 0005-nss-dp-adapt-to-netif_napi_add-changes.patch               文件 1759 字节 mtime 6月 28 23:01
├── 0006-nss_dp_main-Use-a-phy-handle-property-to-connect-to-.patch 文件 5769 字节 mtime 6月 28 23:01
├── 0007-nss-dp-edma-v1-use-NAPI-GRO-by-default.patch               文件 1803 字节 mtime 6月 28 23:01
├── 0008-nss-dp-allow-setting-netdev-name-from-DTS.patch            文件 1563 字节 mtime 6月 28 23:01
├── 0009-nss-dp-switchdev-fix-FDB-roaming.patch                     文件 3347 字节 mtime 6月 28 23:01
├── 0011-01-edma_v1-rework-hw_reset-logic-to-permit-rmmod-and-in.patch 文件 1362 字节 mtime 6月 28 23:01
├── 0011-02-nss_dp_switchdev-correctly-unregister-notifier-on-dp.patch 文件 1564 字节 mtime 6月 28 23:01
├── 0011-03-nss_dp_main-swap-dp_exit-function-call.patch            文件 943 字节 mtime 6月 28 23:01
├── 0011-04-nss_dp_main-call-unregister_netdev-first-in-dp_remov.patch 文件 1158 字节 mtime 6月 28 23:01
├── 0011-05-nss_dp_main-use-phy_detach-instead-of-disconnect-in-.patch 文件 826 字节 mtime 6月 28 23:01
└── 0011-06-edma_v1-skip-edma_disable_port-in-edma_cleanup-subse.patch 文件 1359 字节 mtime 6月 28 23:01
```

**qca-ssdk/**（直接文件 1＋子树 1 目录节点 6 文件）：

```
package/kernel/qca-ssdk/
├── Makefile                          文件 3329 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/qca-ssdk/patches/
├── 0003-Revert-qca-ssdk-enable-invoking-fdb-del-function-for.patch  文件 931 字节 mtime 6月 28 23:01
├── 0004-SSDK-set-OF-node-for-the-SFP-PHY.patch                     文件 3013 字节 mtime 6月 28 23:01
├── 0012-suppress-noisy-error-log.patch                             文件 685 字节 mtime 6月 28 23:01
├── 102-qca-ssdk-support-selecting-PCS-channel-for-PORT3-on-.patch  文件 4782 字节 mtime 6月 28 23:01
├── 103-hsl_phy-add-support-for-AQR114C-B0-PHY.patch                文件 1057 字节 mtime 6月 28 23:01
└── 200-allow-parallel-build.patch                                  文件 1731 字节 mtime 6月 28 23:01
```

**r8101/**（直接文件 1＋子树 1 目录节点 1 文件）：

```
package/kernel/r8101/
├── Makefile                          文件 840 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/r8101/patches/
└── 110-r8101-print-link-speed-and-duplex-mode.patch                文件 3690 字节 mtime 6月 28 23:01
```

**r8125/**（直接文件 1＋子树 1 目录节点 3 文件）：

```
package/kernel/r8125/
├── Makefile                          文件 936 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/r8125/patches/
├── 110-r8125-print-link-speed-and-duplex-mode.patch                文件 3441 字节 mtime 6月 28 23:01
├── 120-add-LED-configuration-from-OF.patch                         文件 1248 字节 mtime 6月 28 23:01
└── 130-add-devname-configuration-from-OF.patch                     文件 660 字节 mtime 6月 28 23:01
```

**r8126/**（直接文件 1＋子树 1 目录节点 3 文件）：

```
package/kernel/r8126/
├── Makefile                          文件 935 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/r8126/patches/
├── 110-r8126-print-link-speed-and-duplex-mode.patch                文件 3619 字节 mtime 6月 28 23:01
├── 120-add-LED-configuration-from-OF.patch                         文件 1291 字节 mtime 6月 28 23:01
└── 130-add-devname-configuration-from-OF.patch                     文件 660 字节 mtime 6月 28 23:01
```

**r8127/**（直接文件 1＋子树 1 目录节点 1 文件）：

```
package/kernel/r8127/
├── Makefile                          文件 918 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/r8127/patches/
└── 200-r8127-print-link-speed-and-duplex-mode.patch                文件 3797 字节 mtime 6月 28 23:01
```

**r8152/**（直接文件 1＋子树 1 目录节点 1 文件）：

```
package/kernel/r8152/
├── Makefile                          文件 1400 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/r8152/patches/
└── 100-add-LED-configuration-from-OF.patch                         文件 1842 字节 mtime 6月 28 23:01
```

**r8168/**（直接文件 1＋子树 1 目录节点 3 文件）：

```
package/kernel/r8168/
├── Makefile                          文件 914 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/r8168/patches/
├── 001-r8168_n-fix-proc_dump_rx_desc_2-on-32-bits.patch            文件 1332 字节 mtime 6月 28 23:01
├── 110-r8168-print-link-speed-and-duplex-mode.patch                文件 3439 字节 mtime 6月 28 23:01
└── 120-r8168-add-LED-configuration-from-OF.patch                   文件 1065 字节 mtime 6月 28 23:01
```

**rtc-rv5c386a/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/rtc-rv5c386a/
├── Makefile                          文件 683 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/rtc-rv5c386a/src/
├── Makefile                          文件 428 字节 mtime 6月 28 23:01
└── rtc.c                             文件 13150 字节 mtime 6月 28 23:01
```

**rtl8188eu/**（直接文件 1＋子树 1 目录节点 5 文件）：

```
package/kernel/rtl8188eu/
├── Makefile                          文件 1698 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/rtl8188eu/patches/
├── 001-use-kernel-byteorder.patch                                  文件 440 字节 mtime 6月 28 23:01
├── 002-use-kernel-wireless-header.patch                            文件 877 字节 mtime 6月 28 23:01
├── 010-disable-default-build-x86.patch                             文件 398 字节 mtime 6月 28 23:01
├── 020-remove-repeat-flies.patch                                   文件 1439 字节 mtime 6月 28 23:01
└── 030-wireless-5.8.patch                                          文件 6948 字节 mtime 6月 28 23:01
```

**rtl8189es/**（直接文件 1＋子树 2 目录节点 4 文件）：

```
package/kernel/rtl8189es/
├── files/                            目录——叶子，见下
├── Makefile                          文件 1656 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/rtl8189es/files/
└── 50_rtl-wifi                       文件 108 字节 mtime 6月 28 23:01
```

```
package/kernel/rtl8189es/patches/
├── 002-use-kernel-wireless-header.patch                            文件 877 字节 mtime 6月 28 23:01
├── 010-remove-repeat-flies.patch                                   文件 1410 字节 mtime 6月 28 23:01
└── 020-wireless-5.8.patch                                          文件 4228 字节 mtime 6月 28 23:01
```

**rtl8261d/**（叶子包，1 文件）：

```
package/kernel/rtl8261d/
└── Makefile                          文件 952 字节 mtime 6月 28 23:01
```

**rtl837x-gsw/**（叶子包，1 文件）：

```
package/kernel/rtl837x-gsw/
└── Makefile                          文件 1012 字节 mtime 6月 28 23:01
```

**rtl8812au-ct/**（直接文件 1＋子树 1 目录节点 9 文件）：

```
package/kernel/rtl8812au-ct/
├── Makefile                          文件 1586 字节 mtime 6月 28 23:01
└── patches/                          目录——叶子，见下
```

```
package/kernel/rtl8812au-ct/patches/
├── 001-use-kernel-byteorder.patch                                  文件 440 字节 mtime 6月 28 23:01
├── 002-vendor_command_policy.patch                                 文件 5136 字节 mtime 6月 28 23:01
├── 003-wireless-5.8.patch                                          文件 1212 字节 mtime 6月 28 23:01
├── 004-remove-extern-inline.patch                                  文件 947 字节 mtime 6月 28 23:01
├── 007-treewide-fix-always-TRUE-condition-warning.patch            文件 2357 字节 mtime 6月 28 23:01
├── 008-fix-ret-status-code-type.patch                              文件 281 字节 mtime 6月 28 23:01
├── 009-fix-build-on-linux-6.7-kernel.patch                         文件 1018 字节 mtime 6月 28 23:01
├── 099-cut-linkid-linux-version-code-conditionals.patch            文件 4223 字节 mtime 6月 28 23:01
└── 100-api_update.patch                                            文件 2898 字节 mtime 6月 28 23:01
```

**trelay/**（直接文件 1＋子树 2 目录节点 5 文件）：

```
package/kernel/trelay/
├── files/                            目录——叶子，见下
├── Makefile                          文件 1335 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/trelay/files/
├── trelay.config                     文件 69 字节 mtime 6月 28 23:01
├── trelay.hotplug                    文件 102 字节 mtime 6月 28 23:01
└── trelay.init                       文件 702 字节 mtime 6月 28 23:01
```

```
package/kernel/trelay/src/
├── Makefile                          文件 20 字节 mtime 6月 28 23:01
└── trelay.c                          文件 6158 字节 mtime 6月 28 23:01
```

**ubnt-ledbar/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/ubnt-ledbar/
├── Makefile                          文件 822 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/ubnt-ledbar/src/
├── leds-ubnt-ledbar.c                文件 6598 字节 mtime 6月 28 23:01
└── Makefile                          文件 28 字节 mtime 6月 28 23:01
```

**ubootenv-nvram/**（直接文件 1＋子树 1 目录节点 2 文件）：

```
package/kernel/ubootenv-nvram/
├── Makefile                          文件 803 字节 mtime 6月 28 23:01
└── src/                              目录——叶子，见下
```

```
package/kernel/ubootenv-nvram/src/
├── Makefile                          文件 26 字节 mtime 6月 28 23:01
└── ubootenv-nvram.c                  文件 3829 字节 mtime 6月 28 23:01
```

计数核对（全节）：34 个包的文件数分项（各包 `find <包> -type f | wc -l` 实测）为 ath10k-ct 12、bcm27xx-gpu-fw 1、bcm63xx-cfe 1、bpf-headers 5、button-hotplug 3、cryptodev-linux 5、dtc 1、gpio-button-hotplug 3、gpio-nct5104d 4、lantiq 217（17 个子包分项见 lantiq 计数核对）、leds-gca230718 3、leds-ws2812b 3、linux 33、mac80211 197（13 个 patches 子目录分项见 mac80211 计数核对）、mt7621-qtn-rgmii 3、mwlwifi 8、nat46 1、qca-nss-dp 16、qca-ssdk 7、r8101 2、r8125 4、r8126 4、r8127 2、r8152 2、r8168 4、rtc-rv5c386a 3、rtl8188eu 6、rtl8189es 5、rtl8261d 1、rtl837x-gsw 1、rtl8812au-ct 10、trelay 6、ubnt-ledbar 3、ubootenv-nvram 3，合计 579，与 `find package/kernel -type f | wc -l`＝579 一致；子树目录节点分项合计 89，加 34 个包自身＝123，与 `find package/kernel -mindepth 1 -type d | wc -l`＝123 一致。kernel 根层硬链接数 36＝2＋34 子目录，与实测一致。全节无符号链接（`find package/kernel -type l | wc -l`＝0）、无隐藏条目（`find package/kernel -name ".*"` 零命中，与第一层 ls -la 双路径互证）。

### 3.8 libs/

当次证据：`ls -l package/libs | cat -n`（2026-08-23）。第二层成员共 46 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/libs/
├── argp-standalone/          （内含 3 子目录 4 文件）
├── elfutils/                 （内含 1 子目录 10 文件）
├── gettext-full/             （内含 3 子目录 5 文件）
├── gmp/                      （内含 2 子目录 1 文件）
├── jansson/                  （内含 0 子目录 1 文件）
├── libbpf/                   （内含 0 子目录 1 文件）
├── libbsd/                   （内含 1 子目录 2 文件）
├── libcap/                   （内含 1 子目录 3 文件）
├── libevent2/                （内含 1 子目录 2 文件）
├── libiconv-full/            （内含 3 子目录 2 文件）
├── libjson-c/                （内含 3 子目录 2 文件）
├── libmd/                    （内含 0 子目录 1 文件）
├── libmnl/                   （内含 1 子目录 2 文件）
├── libnetfilter-conntrack/   （内含 1 子目录 2 文件）
├── libnfnetlink/             （内含 0 子目录 1 文件）
├── libnftnl/                 （内含 1 子目录 2 文件）
├── libnl/                    （内含 0 子目录 1 文件）
├── libnl-tiny/               （内含 0 子目录 1 文件）
├── libpcap/                  （内含 1 子目录 5 文件）
├── libselinux/               （内含 2 子目录 1 文件）
├── libsemanage/              （内含 2 子目录 1 文件）
├── libsepol/                 （内含 2 子目录 1 文件）
├── libtool/                  （内含 0 子目录 1 文件）
├── libtraceevent/            （内含 0 子目录 1 文件）
├── libtracefs/               （内含 0 子目录 1 文件）
├── libubox/                  （内含 2 子目录 1 文件）
├── libunistring/             （内含 2 子目录 1 文件）
├── libunwind/                （内含 1 子目录 5 文件）
├── libusb/                   （内含 0 子目录 1 文件）
├── libxml2/                  （内含 2 子目录 1 文件）
├── mbedtls/                  （内含 1 子目录 6 文件）
├── mpfr/                     （内含 1 子目录 2 文件）
├── musl-fts/                 （内含 2 子目录 1 文件）
├── ncurses/                  （内含 3 子目录 7 文件）
├── nettle/                   （内含 1 子目录 3 文件）
├── openssl/                  （内含 2 子目录 16 文件）
├── pcre2/                    （内含 2 子目录 2 文件）
├── popt/                     （内含 1 子目录 2 文件）
├── readline/                 （内含 3 子目录 3 文件）
├── sysfsutils/               （内含 2 子目录 5 文件）
├── toolchain/                （内含 2 子目录 2 文件）
├── uclient/                  （内含 0 子目录 1 文件）
├── udebug/                   （内含 1 子目录 3 文件）
├── ustream-ssl/              （内含 0 子目录 1 文件）
├── wolfssl/                  （内含 1 子目录 3 文件）
└── zlib/                     （内含 1 子目录 6 文件）
```

计数核对：各包内部子目录数合计 58，加 46 个包自身＝104，与全子树实测 104 一致；文件数合计 126，与全子树实测 126 一致。libs 根层硬链接数 48＝2＋46 子目录，与实测一致。

### 3.9 mtk/

当次证据：`ls -l package/mtk | cat -n`（2026-08-23）。第二层成员共 2 个，全部为目录。按本册深度分档，两者只占行不进内部（深入见后续分册）。

```
package/mtk/
├── applications/   未深入——MTK 应用层包集（深入见后续分册）（内含 936 子目录 1279 文件）
└── drivers/        未深入——MTK 驱动层包集，本仓 Wi-Fi 私有驱动栈所在（深入见后续分册）（内含 399 子目录 2949 文件）
```

计数核对：mtk 根层硬链接数 4＝2＋2 子目录，与实测一致。规模括注（2026-08-24 kernel 全查轮补充）：两行数字为 `find package/mtk/<目录> -mindepth 1 -type d | wc -l`／`find package/mtk/<目录> -type f | wc -l` 当次实测；两分项相加 399＋936＝1335，加两目录自身 2 个＝1337，与 `find package/mtk -mindepth 1 -type d | wc -l`＝1337 一致；文件 2949＋1279＝4228，与 `find package/mtk -type f | wc -l`＝4228 一致。

符号链接现象备注（只记现象不进内部）：mtk 子树内存在 2 个符号链接，均位于 applications 第三层以下的语言目录——`applications/luci-app-wrtbwmon/po/zh-cn -> zh_Hans` 与 `applications/5g-modem/luci-app-sms-tool/po/zh_Hans -> zh-cn`（指向文本从当次 `ls -l` 输出逐字复制；两者互以对方包的语言目录名为目标，是否悬空属内容层，本册不判断）。此现象不涉及本册任何已登记数字（mtk 按分档未深入）。

### 3.10 network/

当次证据：`ls -l package/network | cat -n`（2026-08-23）。第二层成员共 4 个，全部为目录，无直接文件。注意：本目录的第二层不是包而是分类层（config、ipv6、services、utils），包在第三层——按本册深度分档第三层起不进，以下按规模统计占行。

```
package/network/
├── config/    分类层，未深入（内含 78 子目录 99 文件）
├── ipv6/      分类层，未深入（内含 19 子目录 25 文件）
├── services/  分类层，未深入（内含 47 子目录 251 文件）
└── utils/     分类层，未深入（内含 71 子目录 491 文件）
```

计数核对：四项内部子目录数合计 215，加 4 个分类目录自身＝219，与全子树实测 219 一致；文件数合计 866，与全子树实测 866 一致。network 根层硬链接数 6＝2＋4 子目录，与实测一致。

### 3.11 system/

当次证据：`ls -l package/system | cat -n`（2026-08-23）。第二层成员共 21 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/system/
├── apk/               （内含 3 子目录 3 文件）
├── ca-certificates/   （内含 0 子目录 1 文件）
├── fstools/           （内含 2 子目录 8 文件）
├── fwtool/            （内含 2 子目录 1 文件）
├── gpio-cdev/         （内含 2 子目录 2 文件）
├── iucode-tool/       （内含 3 子目录 4 文件）
├── mtd/               （内含 1 子目录 21 文件）
├── openwrt-keyring/   （内含 0 子目录 1 文件）
├── opkg/              （内含 3 子目录 6 文件）
├── procd/             （内含 1 子目录 7 文件）
├── refpolicy/         （内含 2 子目录 3 文件）
├── rpcd/              （内含 2 子目录 6 文件）
├── selinux-policy/    （内含 1 子目录 2 文件）
├── ubox/              （内含 1 子目录 4 文件）
├── ubus/              （内含 0 子目录 1 文件）
├── ucert/             （内含 2 子目录 1 文件）
├── uci/               （内含 3 子目录 2 文件）
├── urandom-seed/      （内含 6 子目录 4 文件）
├── urngd/             （内含 2 子目录 3 文件）
├── usign/             （内含 2 子目录 1 文件）
└── zram-swap/         （内含 1 子目录 2 文件）
```

计数核对：各包内部子目录数合计 39，加 21 个包自身＝60，与全子树实测 60 一致；文件数合计 83，与全子树实测 83 一致。system 根层硬链接数 23＝2＋21 子目录，与实测一致。

### 3.12 utils/

当次证据：`ls -l package/utils | cat -n`（2026-08-23）。第二层成员共 45 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/utils/
├── adb/               （内含 1 子目录 5 文件）
├── audit/             （内含 3 子目录 2 文件）
├── bcm27xx-utils/     （内含 1 子目录 3 文件）
├── bcm4908img/        （内含 3 子目录 3 文件）
├── bsdiff/            （内含 3 子目录 4 文件）
├── busybox/           （内含 28 子目录 54 文件）
├── bzip2/             （内含 3 子目录 3 文件）
├── checkpolicy/       （内含 2 子目录 1 文件）
├── ct-bugcheck/       （内含 1 子目录 4 文件）
├── debugcc/           （内含 0 子目录 1 文件）
├── dns320l-mcu/       （内含 1 子目录 2 文件）
├── dtc/               （内含 0 子目录 1 文件）
├── e2fsprogs/         （内含 4 子目录 6 文件）
├── f2fs-tools/        （内含 1 子目录 2 文件）
├── fbtest/            （内含 1 子目录 3 文件）
├── firmware-utils/    （内含 0 子目录 1 文件）
├── fitblk/            （内含 2 子目录 4 文件）
├── fritz-tools/       （内含 1 子目录 6 文件）
├── jboot-tools/       （内含 1 子目录 4 文件）
├── jsonfilter/        （内含 0 子目录 1 文件）
├── lua/               （内含 4 子目录 24 文件）
├── lua5.3/            （内含 4 子目录 8 文件）
├── mdadm/             （内含 2 子目录 11 文件）
├── mhz/               （内含 1 子目录 2 文件）
├── mtd-utils/         （内含 1 子目录 3 文件）
├── nvram/             （内含 2 子目录 9 文件）
├── omnia-eeprom/      （内含 0 子目录 1 文件）
├── omnia-mcutool/     （内含 0 子目录 1 文件）
├── osafeloader/       （内含 1 子目录 5 文件）
├── pcat-manager/      （内含 1 子目录 2 文件）
├── policycoreutils/   （内含 2 子目录 1 文件）
├── px5g-mbedtls/      （内含 0 子目录 2 文件）
├── px5g-wolfssl/      （内含 0 子目录 2 文件）
├── ravpower-mcu/      （内含 0 子目录 1 文件）
├── secilc/            （内含 2 子目录 1 文件）
├── spidev_test/       （内含 0 子目录 1 文件）
├── ucode/             （内含 2 子目录 1 文件）
├── ucode-mod-bpf/     （内含 1 子目录 2 文件）
├── uencrypt/          （内含 1 子目录 6 文件）
├── ugps/              （内含 1 子目录 3 文件）
├── usbgadget/         （内含 2 子目录 5 文件）
├── usbmode/           （内含 2 子目录 5 文件）
├── util-linux/        （内含 0 子目录 1 文件）
├── yafut/             （内含 0 子目录 1 文件）
└── zyxel-bootconfig/  （内含 2 子目录 4 文件）
```

同名现象记录：`dtc` 在本层（package/utils/dtc）与 package/kernel/dtc 各有一处，只记现象不分析。px5g-mbedtls 与 px5g-wolfssl 名称成对（mbedtls/wolfssl 两个实现变体），lua 与 lua5.3 同理——均为名称层面的观察。

计数核对：各包内部子目录数合计 87，加 45 个包自身＝132，与全子树实测 132 一致；文件数合计 212，与全子树实测 212 一致。utils 根层硬链接数 47＝2＋45 子目录，与实测一致。

## 4. 构建文件分布节

当次证据：对每个第一层目录执行 `find package/<目录> -name "Makefile" | wc -l` 与 `find package/<目录> -name "*.mk" | wc -l`（2026-08-23 当次实测）；全层合计为 `find package -name ...` 同口径实测。

| 第一层目录 | Makefile 数 | *.mk 数 |
|---|---|---|
| base-files | 1 | 0 |
| boot | 41 | 2 |
| devel | 11 | 0 |
| emortal | 6 | 0 |
| feeds | 0 | 0 |
| firmware | 26 | 17 |
| kernel | 66 | 34 |
| libs | 46 | 0 |
| mtk | 132 | 144 |
| network | 71 | 0 |
| system | 22 | 0 |
| utils | 51 | 0 |
| **第一层 12 目录合计** | **473** | **197** |
| package 根层直接文件 | 1（package/Makefile，见第 2 节） | 0 |
| **package 全层合计** | **474** | **197** |

计数核对与差异解释：12 个第一层目录的 Makefile 分项和为 473，全层实测 474——差 1 来自 `package/Makefile` 根层文件本身（第一层目录的统计不覆盖根层直接文件；`find package -maxdepth 1 -name "Makefile"` 当次输出恰为 `package/Makefile` 一条），473＋1＝474 吻合。*.mk 分项和 197 与全层实测 197 相等，且 `find package -maxdepth 1 -name "*.mk" | wc -l`＝0，说明根层无 .mk 文件（负结论经分项加总与直接查找两条路径确认）。全层目录总数（含 package 自身）：`find package -type d | wc -l`＝2184。

kernel 深入轮复核（2026-08-24 当次 find 重跑）：`find package/kernel -name "Makefile" | wc -l`＝66、`find package/kernel -name "*.mk" | wc -l`＝34、`find package -name "Makefile" | wc -l`＝474、`find package -name "*.mk" | wc -l`＝197——上表 kernel 行与两项合计均与登记一致，本表无需订正。

## 5. 自我声明节

**覆盖口径**：
- 全量逐项登记：package 根层直接文件（Makefile 1 个，带字节数＋mtime）；12 个第一层子目录中的 11 个其第二层成员逐一占行带规模统计——boot、devel、emortal、firmware、libs、system、utils 共 7 个纯包子目录清单，base-files 的 1 个子目录＋2 个直接文件清单，network 的 4 个分类目录占行（其包在第三层，本册不进），mtk 的 2 个成员占行标未深入；feeds 按 feed 落点形态单独登记（4 个符号链接落点，routing／telephony 全名单，luci／packages 数量＋指向规律＋首尾抽样）。
- kernel 深入轮全量档（2026-08-24）：package/kernel/ 的 34 个包全部逐包进入内部到叶子——每个包的包层文件与全部子目录、文件条目（名称＋字节数＋mtime）逐条登记；lantiq 的 17 个子包与 mac80211 的 patches 13 个子目录按子包／子目录分块推进并各自计数闭合。全树 123 目录节点（含 34 包自身）、579 文件无未登记项。
- 以统计形式覆盖、不逐项登记：除 kernel 外各第二层包目录的第三层及更深内容，仅以"内含 N 子目录 M 文件"汇总数字出现（口径：`find <包> -mindepth 1 -type d | wc -l` 与 `find <包> -type f | wc -l`）。此类覆盖的深层子目录共 514 个（base-files files 24＋boot 58＋devel 8＋emortal 9＋firmware 16＋libs 58＋network 215＋system 39＋utils 87）；深层文件合计见各分节（如需精确到个位须重跑各包 find）。
- 未深入清单（只占行、对其内部不作任何清单级声称）：package/mtk/applications、package/mtk/drivers（深入见后续分册）；network 的 config、ipv6、services、utils 四个分类层的第三层；feeds 四落点的链接目标内部（仓库根 feeds/ 子树不归本册范围）。

**登记数量（当次工具序号/计数汇总，非人工点数）**：
- 目录节点共 334 个＝第一层 12＋第二层 233＋kernel 深层内部 89（2026-08-24 深入轮新增；第二层 233 的构成：base-files 1＋boot 41＋devel 11＋emortal 6＋feeds 4＋firmware 18＋kernel 34＋libs 46＋mtk 2＋network 4＋system 21＋utils 45）。
- 文件条目共 582 个＝2026-08-23 轮 3 个（package 根层 Makefile，6188 字节；base-files 第二层的 image-config.in 与 Makefile）＋2026-08-24 深入轮 kernel 全量 579 个。
- 符号链接条目共 2017 个（luci 235＋packages 1715＋routing 29＋telephony 38），其中 67 个（routing＋telephony）全名单列出，其余抽样登记；kernel 子树经深入轮实测零符号链接、零隐藏条目。
- 每个第一层目录的分节数字均有双重核对：逐包 find 分项加总 vs 全子树单次 find 总数，12 节全部吻合；另有 ls 硬链接数旁证 13 处全部吻合。kernel 深入轮另以多路径 find 分块加总对账：32 个小包文件合计实测 165，与 lantiq 217＋mac80211 197 相加闭合于 579；目录账 34 包自身＋lantiq 40＋mac80211 15＋小包深层 34＝123 闭合。

**数据来源**：2026-08-23 建造轮登记（第 2、3.1—3.6、3.8—3.12 节、第 4 节主体与本节建造轮数字）来自当次命令输出的逐字抄录或工具计数（基准时刻 19:57:42 CST）——`ls -l … | cat -n`（清单）、`find … | wc -l`（规模与构建文件分布）、`date`（基准时间）。2026-08-24 kernel 深入轮登记（3.7 节全量档、第 4 节复核句、本节深入轮增量）来自当次命令输出的逐字抄录或工具计数（基准时刻 03:54:15 CST 起，当次 date 实测）——`ls -la <路径> | cat -n`（各层清单，含隐藏文件）、`find … | wc -l`（规模对账与构建文件复核）、多路径 find 分块计数一次（32 个小包加总交叉验证）。两轮均未使用记忆值、文档转述值或旧档案照抄值；01-target.md、03-package-mtk-drivers.md 仅作形态参照，其内容未进入本册任何事实性登记。

**时点声明**：文中 mtime 为仓库文件系统在测绘时刻的属性快照（建造轮 2026-08-23、深入轮 2026-08-24 两个时点；kernel 子树全部条目 mtime 实测均为 `6月 28 23:01`），仅表明时点；此后 package/ 若有任何增删改，本档案即过时，引用前需重验。

**遗留说明**：无未完成小节；本册浅层总图＋kernel 深入全量档范围内全部计划小节均已存档。其余第一层目录的内部深入归后续轮次。

## kernel 全查轮修订登记

**轮次与时点**：kernel 全查轮，2026 年 08 月 24 日开工（当次 `date` 实测 `2026年 08月 24日 星期一 22:31:18 CST`）。独立测绘先行（`tmp/ai-sessions/20260824-02-kernel独立测绘稿.md`：34 包三口径＋逐目录 ls 清单＋全树四口径，全程未读本册），后以独立实测对本册逐段比对。核对结论：三处计数核对段（lantiq、mac80211、全节）分项与合计全部复算一致；41 个小节标题括注中 37 个一致、4 处差异；清单逐条登记中 1 处文件名转录笔误；节首口径声明文字与实际执行不一致。以下为全部改动（位置以改动前行为准）：

1. **3.7 节节首口径声明（原 232 行）**："对账互证"改为"清单与计数互证"；括注口径句"文件数由 `find <包> -type f | wc -l` 实测（含包层直接文件）"改为"子树文件数为该包各展开清单的文件条目合计（不含包根层直接文件；各包 find 总数＝直接文件数＋子树文件数，见节末计数核对的 find 分项）"。依据：41 个小节标题的实际用法无一例外为不含直接文件的口径（实证样本 ath10k-ct 括注 11 对 find 12、bpf-headers 括注 4 对 find 5 等）；按任务规则以实际执行为准修正声明文字。
2. **bpf-headers 小节标题（原 271 行）**：括注"直接文件 1＋子树 **4** 目录节点 4 文件"改为"**5** 目录节点"。依据：`find package/kernel/bpf-headers -mindepth 1 -type d | wc -l` 当次输出 5（files、patches、src、src/include、src/include/generated）。
3. **lantiq/ltq-ptm 小节标题（原 509 行）**：括注"直接文件 1＋子树 2 目录节点 **26** 文件"改为"**28** 文件"。依据：patches 2＋src 26＝28 个子树文件（两块清单条目数经工具序号核对）；旁证为本节 lantiq 计数核对段 find 分项 29＝1＋2＋28 正确无误，仅标题漏计 patches 的 2 个补丁。
4. **lantiq/vrx518_ep 小节标题（原 735 行）**：括注"直接文件 1＋子树 **4** 目录节点 15 文件"改为"**5** 目录节点"。依据：find 实测 5（patches、src、src/include、src/include/net、src/test）；旁证为 lantiq 计数核对段"目录节点分项合计 23"仅在 ep 记 5 时成立。
5. **mac80211 小节标题（原 878 行）**：括注"直接文件 7＋子树 **8** 目录节点 190 文件"改为"**15** 目录节点"。依据：find 实测 15（scripts＋patches＋其下 13 子目录）；本节 mac80211 计数核对段自记 15 且与 find 一致，同节内核对段与小节标题此前互相矛盾，现统一为 15。
6. **ath9k 补丁块 350 号文件名（原 955 行）**：`350-ath9k_hw-reset-Ahb-WMAC-interface-on-AR91xx.patch` 改为 `350-ath9k_hw-reset-AHB-WMAC-interface-on-AR91xx.patch`（Ahb→AHB）。依据：磁盘实测（`ls package/kernel/mac80211/patches/ath9k | grep "^350"` 输出 AHB 全大写）；字节数 602 无误。
7. **第 1 章深度分档声明 kernel 句（原 25 行）**："各段带规模统计与计数核对"改为"各段带规模统计括注，lantiq 与 mac80211 两块及节末另设计数核对段"。依据：实际执行中独立计数核对段仅上述三处，原句过度声称。
8. **第 2 章总树节形态升级（原 33–50 行区域）**：13 个成员行中 12 个第一层目录行尾补规模括注"内含 N 子目录 M 文件"，feeds 行注明链接落点性质与链接总数；总树代码块前新增一段括注口径与数据来源说明。数据：boot 99/488、devel 19/24、emortal 15/23、firmware 34/51、kernel 123/579、libs 104/126、network 219/866、system 60/83、utils 132/212 九项为 2026-08-24 当次 find 实测且与各分节计数核对段既有合计逐项一致；base-files 25/96、feeds 4 目／0 普通文件、mtk 1337/4228 三项为本轮新增实测（档案原无全树合计）；feeds 链接总数 2017 引自第 5 章登记数量声明。升级目的：读者停在任一目录行即可获得该目录规模，不必跳转分节。
9. **3.9 mtk 节两个占行（原 1510–1512 行区域）**：applications 与 drivers 两行行尾分别补"（内含 936 子目录 1279 文件）"与"（内含 399 子目录 2949 文件）"；计数核对段补两句分项相加说明（399＋936＋2 自身＝1337 与整树 find 一致、2949＋1279＝4228 与整树 find 一致）。依据：2026-08-24 当次 find 实测；属通读发现的同类导航问题（占行无规模）一并处置。

**未改动项声明**：除上列九处外，本册其余内容零改动；三处计数核对段、41 个小节中的其余 37 个标题、全部清单条目（名称＋字节数＋mtime）、第 4 章构建文件分布表及其 kernel 复核句、第 5 章既有声明均与本轮独立实测一致或不在本轮被审范围，保持原样。

