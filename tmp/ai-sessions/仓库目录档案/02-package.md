# 仓库目录档案 02：package/

## 1. 文件头

**性质**：本册是 package/ 目录的浅层总图档案——总树＋第一层 12 目录分节＋第二层清单＋构建文件分布统计。是测绘不是探索：每个对象在哪、叫什么、多大，逐字登记。读者是不带任何上下文的人，看完本册不看仓库也知道 package/ 的结构轮廓。package/mtk/drivers 等核心块的深入测绘由后续分册承担，本册不进第三层。

**范围声明**：
- 只测结构本体：目录树、第二层包目录清单（含规模统计）与第二层直接文件清单。
- 不登记文件行数，不读 package/ 下任何文件的正文，不做内容判断。
- 不做 rz 标记扫描（修改痕迹另有登记处）。
- 不做编译归属/编译面分析（内容层不归本册）。

**基准日期**：2026 年 08 月 23 日（当次 date 实测输出：`2026年 08月 23日 星期日 19:57:42 CST`）。文中全部 mtime 均为截至该日快照，仅表明时点，不作论证依据；ls -l 对六个月内的 mtime 省略年份，本册按其原样登记（如 `6月 28 23:01`，年份即基准年 2026）。

**口径声明**：
- 测绘方式：逐层 `ls -l <路径> | cat -n` 全量输出，一层看完再进下一层；规模统计用 `find <路径> | wc -l` 纯计数；不用 find 递归拍平做清单。
- 目录节点：名称一行；目录自身的字节数无意义，不登记。
- 文件条目：名称＋字节数＋mtime，从当次 ls -l 输出逐字复制。
- 第二层包目录行内标注规模统计：内含子目录数／文件数（子目录数为 `find ... -mindepth 1 -type d | wc -l` 实测，文件数为 `find ... -type f | wc -l` 实测）；第三层起不进，标注"未深入"。
- 同名/多副本现象：就地标注现象与另一处位置，只记现象不分析。
- 负结论（"不存在/没有"类）：换至少一条路径再验一次后才允许写下。

**深度分档声明**：
- 本体登记档：package/ 根层直接文件（Makefile）全部登记；12 个第一层子目录各占一行并展开到第二层。
- 第二层登记档：各第一层目录下的包目录逐个占一行（带规模统计），直接文件全部登记；第三层起一律不进。
- 未深入档（只占行）：`package/mtk/` 第二层 drivers、applications 各占一行，标"深入见后续分册"；`package/feeds/` 按当次实测构成如实登记。

**形态参照指引**：本册节结构与树的画法学自同库已验收的 `tmp/ai-sessions/仓库目录档案/01-target.md`（文件头/总树/分节/自我声明的骨架，分支线 │ ├─ └─ 完整、条目行格式统一的画法）。注：tmp/ 下文件非永久保留物，此路径仅作线索使用。

## 2. package 总树节

当次证据：`ls -l package | cat -n`（2026-08-23）。根层成员共 13 个：直接文件 1 个，子目录 12 个。

```
package/
├── Makefile         文件 6188 字节 mtime 6月 28 23:01（OpenWrt 包层总入口 Makefile，名称按登记、内容未读）
├── base-files/      第一层目录——展开到第二层，见第 3.1 节
├── boot/            第一层目录——展开到第二层，见第 3.2 节
├── devel/           第一层目录——展开到第二层，见第 3.3 节
├── emortal/         第一层目录——展开到第二层，见第 3.4 节
├── feeds/           第一层目录——feed 落点目录，按当次实测构成登记，见第 3.5 节
├── firmware/        第一层目录——展开到第二层，见第 3.6 节
├── kernel/          第一层目录——展开到第二层，见第 3.7 节
├── libs/            第一层目录——展开到第二层，见第 3.8 节
├── mtk/             第一层目录——第二层占行不进内部（drivers、applications 深入见后续分册），见第 3.9 节
├── network/         第一层目录——展开到第二层，见第 3.10 节
├── system/          第一层目录——展开到第二层，见第 3.11 节
└── utils/           第一层目录——展开到第二层，见第 3.12 节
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

计数核对（2026-08-23 复查轮按声明口径单独实测订正）：files/ 内含子目录 `find package/base-files/files -mindepth 1 -type d | wc -l`＝24；普通文件 `find package/base-files/files -type f | wc -l`＝94；符号链接 `find package/base-files/files -type l | wc -l`＝1（该链接未展开登记）。初稿曾以全树数推算（96−1＝95）误记为 95 文件且未发现符号链接——错误在于根层直接文件是 2 个而非 1 个，且 `-type f` 口径本就不含符号链接，总数对不等于构成对；复查轮已按声明口径逐项实测订正。base-files 根层硬链接数 3＝2＋1 子目录，与实测一致。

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

### 3.7 kernel/

当次证据：`ls -l package/kernel | cat -n`（2026-08-23）。第二层成员共 34 个，全部为包子目录，无直接文件。规模统计口径同 3.2 节。

```
package/kernel/
├── ath10k-ct/             （内含 1 子目录 12 文件）
├── bcm27xx-gpu-fw/        （内含 0 子目录 1 文件）
├── bcm63xx-cfe/           （内含 0 子目录 1 文件）
├── bpf-headers/           （内含 5 子目录 5 文件）
├── button-hotplug/        （内含 1 子目录 3 文件）
├── cryptodev-linux/       （内含 1 子目录 5 文件）
├── dtc/                   （内含 1 子目录 1 文件）
├── gpio-button-hotplug/   （内含 1 子目录 3 文件）
├── gpio-nct5104d/         （内含 1 子目录 4 文件）
├── lantiq/                （内含 40 子目录 217 文件；名称含 lantiq——上游平台包，非本设备平台）
├── leds-gca230718/        （内含 1 子目录 3 文件）
├── leds-ws2812b/          （内含 1 子目录 3 文件）
├── linux/                 （内含 2 子目录 33 文件）
├── mac80211/              （内含 15 子目录 197 文件）
├── mt7621-qtn-rgmii/      （内含 1 子目录 3 文件）
├── mwlwifi/               （内含 1 子目录 8 文件）
├── nat46/                 （内含 0 子目录 1 文件）
├── qca-nss-dp/            （内含 1 子目录 16 文件）
├── qca-ssdk/              （内含 1 子目录 7 文件）
├── r8101/                 （内含 1 子目录 2 文件）
├── r8125/                 （内含 1 子目录 4 文件）
├── r8126/                 （内含 1 子目录 4 文件）
├── r8127/                 （内含 1 子目录 2 文件）
├── r8152/                 （内含 1 子目录 2 文件）
├── r8168/                 （内含 1 子目录 4 文件）
├── rtc-rv5c386a/          （内含 1 子目录 3 文件）
├── rtl8188eu/             （内含 1 子目录 6 文件）
├── rtl8189es/             （内含 2 子目录 5 文件）
├── rtl8261d/              （内含 0 子目录 1 文件）
├── rtl837x-gsw/           （内含 0 子目录 1 文件）
├── rtl8812au-ct/          （内含 1 子目录 10 文件）
├── trelay/                （内含 2 子目录 6 文件）
├── ubnt-ledbar/           （内含 1 子目录 3 文件）
└── ubootenv-nvram/        （内含 1 子目录 3 文件）
```

计数核对：各包内部子目录数合计 89，加 34 个包自身＝123，与全子树实测 123 一致；文件数合计 579，与全子树实测 579 一致。kernel 根层硬链接数 36＝2＋34 子目录，与实测一致。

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
├── applications/   未深入——MTK 应用层包集（深入见后续分册）
└── drivers/        未深入——MTK 驱动层包集，本仓 Wi-Fi 私有驱动栈所在（深入见后续分册）
```

计数核对：mtk 根层硬链接数 4＝2＋2 子目录，与实测一致。

符号链接现象备注（2026-08-23 复查轮 `-type l` 口径复查命中，只记现象不进内部）：mtk 子树内存在 2 个符号链接，均位于 applications 第三层以下的语言目录——`applications/luci-app-wrtbwmon/po/zh-cn -> zh_Hans` 与 `applications/5g-modem/luci-app-sms-tool/po/zh_Hans -> zh-cn`（指向文本从当次 `ls -l` 输出逐字复制；两者互以对方包的语言目录名为目标，是否悬空属内容层，本册不判断）。此现象不涉及本册任何已登记数字（mtk 按分档未深入）。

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

## 5. 自我声明节

**覆盖口径**：
- 全量逐项登记：package 根层直接文件（Makefile 1 个，带字节数＋mtime）；12 个第一层子目录中的 11 个其第二层成员逐一占行带规模统计——boot、devel、emortal、firmware、kernel、libs、system、utils 共 8 个纯包子目录清单，base-files 的 1 个子目录＋2 个直接文件清单，network 的 4 个分类目录占行（其包在第三层，本册不进），mtk 的 2 个成员占行标未深入；feeds 按 feed 落点形态单独登记（4 个符号链接落点，routing／telephony 全名单，luci／packages 数量＋指向规律＋首尾抽样）。
- 以统计形式覆盖、不逐项登记：各第二层包目录的第三层及更深内容，仅以"内含 N 子目录 M 文件"汇总数字出现（口径：`find <包> -mindepth 1 -type d | wc -l` 与 `find <包> -type f | wc -l`）。此类覆盖的深层子目录共 603 个、深层文件合计见各分节（如需精确到个位须重跑各包 find）。
- 未深入清单（只占行、对其内部不作任何清单级声称）：package/mtk/applications、package/mtk/drivers（深入见后续分册）；network 的 config、ipv6、services、utils 四个分类层的第三层；feeds 四落点的链接目标内部（仓库根 feeds/ 子树不归本册范围）。

**登记数量（当次工具序号/计数汇总，非人工点数）**：
- 目录节点共 245 个＝第一层 12＋第二层 233（base-files 1＋boot 41＋devel 11＋emortal 6＋feeds 4＋firmware 18＋kernel 34＋libs 46＋mtk 2＋network 4＋system 21＋utils 45）。
- 文件条目共 1 个（package 根层 Makefile，6188 字节）；第二层直接文件另 2 个（base-files 的 image-config.in 与 Makefile）。
- 符号链接条目共 2017 个（luci 235＋packages 1715＋routing 29＋telephony 38），其中 67 个（routing＋telephony）全名单列出，其余抽样登记。
- 每个第一层目录的分节数字均有双重核对：逐包 find 分项加总 vs 全子树单次 find 总数，12 节全部吻合；另有 ls 硬链接数旁证 13 处全部吻合。

**数据来源**：全部登记来自 2026-08-23 当次命令输出的逐字抄录或工具计数（基准时刻 19:57:42 CST）——`ls -l … | cat -n`（清单）、`find … | wc -l`（规模与构建文件分布）、`date`（基准时间）。未使用任何记忆值、文档转述值或旧档案照抄值；01-target.md 仅作形态参照，其内容未进入本册任何事实性登记。

**时点声明**：文中 mtime 为仓库文件系统在测绘时刻的属性快照，仅表明时点；此后 package/ 若有任何增删改，本档案即过时，引用前需重验。

**与主会话参考值比对**：主会话给的三项参考值——全层目录总数 2184、Makefile 474、*.mk 197——本册当次实测分别为 2184、474、197，三项全部一致，无偏差需要登记。

**复查轮重跑比对（2026-08-23 第二轮，基准时刻 20:47:26 CST）**：对全册各节覆盖的每个目录重新执行 `ls -l … | cat -n` 与 `find … | wc -l`，以当次新输出逐条比对（禁止使用建造时的旧输出）。逐节结果：
- 第 2 节 package 总树：本节重跑比对无差异（当次命令数 1）。
- 3.1 base-files：本节重跑发现构成错误并订正（files/ 的"95 文件"实为 94 普通文件＋1 符号链接；订正依据为按声明口径的单独实测，当次命令数 2），详见失误记录第 4 条。
- 3.2 boot：本节重跑比对无差异（当次命令数 4）。
- 3.3 devel：本节重跑比对无差异（当次命令数 1）。
- 3.4 emortal：本节重跑比对无差异（当次命令数 1）。
- 3.5 feeds：本节重跑比对无差异（luci 235／packages 1715 三路／routing 29／telephony 38 及四条链接目标抽样，当次命令数 3）。
- 3.6 firmware：本节重跑比对无差异（当次命令数 1）。
- 3.7 kernel：本节重跑比对无差异（当次命令数 2）。
- 3.8 libs：本节重跑比对无差异（当次命令数 2；首轮核对在上轮会话中断时只完成一半，本轮补齐文件数循环与总数后闭合）。
- 3.9 mtk：本节规模登记重跑无差异（当次命令数 1）；`-type l` 复查命中 2 个符号链接，已补现象备注于该节（另用定位命令 2 条）。
- 3.10 network：本节重跑比对无差异（当次命令数 1）。
- 3.11 system：本节重跑比对无差异（当次命令数 1）。
- 3.12 utils：本节重跑比对无差异（当次命令数 2）。
- 第 4 节构建文件分布：本节重跑比对无差异（24 个分项＋全层 474/197＋根层验证＋目录总数 2184，当次命令数 2）。

**符号链接口径复查（2026-08-23 复查轮新增）**：对其余第一层目录逐个执行 `find <目录> -type l | wc -l`（feeds 除外，其符号链接构成本册已单独登记）：boot、devel、emortal、firmware、kernel、libs、network、system、utils 九个目录零命中，这些分节的"-type f 文件数"统计口径成立；base-files 命中 1（位于 files/ 内，已订正入 3.1 节）；mtk 命中 2（位于 applications 第三层以下语言目录，已在 3.9 节补现象备注，不涉及任何已登记数字）。

**写入过程失误记录（如实登记）**：共四处。（1）3.5 节 luci 计数初稿写"三路一致"，实际只执行了两路核对（cat -n 序号推算＋ls -1 计数），发现后当场改为"两路一致"；（2）测绘 packages 落点时 `ls -l | cat -n` 全量输出超出工具消息上限被自动截断（非主动截断，完整日志存于会话任务文件），随即改用三条独立计数命令（ls -l 行数、ls -1 计数、find -mindepth 1 计数）交叉锁定总数 1715，并以首部抽样＋指向规律方式登记构成，放弃逐条抄录 1715 行；（3）首次交付前的收尾自查列"剩余未读区间"清单时漏列 3.12 节开头（本文件 386–429 行区域），导致该段从未被回读的情况下交付消息声称了"全文回读完毕"——经主会话追问后重建全部 Read 区间才暴露，随后补读该段并逐项核对（内容无误，错在声称而非数据），同轮还补做了自我声明修正处的写后读确认。此条是"盘点凭印象代替区间核对"的过程失误，数据层未受影响，但声称失实本身就是虚标完成度，特此登记；（4）3.1 节 files/ 构成登记错误：初稿以全树推算式 96−1＝95 登记为"95 文件"，实际根层直接文件是 2 个（image-config.in 与 Makefile）而非 1 个，且 `-type f` 声明口径本就不含符号链接——按声明口径单独实测应为 94 普通文件＋1 个此前完全未发现的符号链接（`find package/base-files/files -type f | wc -l`＝94、`-type l | wc -l`＝1）；95 碰巧等于条目总数（94＋1），使建造轮与第一轮自查的脑内复核两次都未暴露。建造时错一次、自查轮用同一错算式再错一次，两轮均未按声明口径重新实测，根因是"验证了总数对不对、没验证构成对不对"以及用记忆里的旧输出做脑内复核代替重新跑命令。经主会话验收指出后按正确口径实测订正（复查轮第 4 条教训：声明什么口径，就按什么口径实测；总数对不等于构成对）。

**遗留说明**：无未完成小节；本册浅层总图范围内全部计划小节均已落盘，复查轮订正与补充均已写后读确认。

