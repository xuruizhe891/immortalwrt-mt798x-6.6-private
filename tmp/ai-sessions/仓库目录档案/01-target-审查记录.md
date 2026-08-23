# 审查记录：仓库目录档案 01-target.md 独立重做式全查

## 0. 审查基本信息

**审查对象**：`tmp/ai-sessions/仓库目录档案/01-target.md`（当次实测 104039 字节，1229 行，mtime 2026-08-23 18:35）。

**基准日期与方法声明**：
- 本审查当次 date 实测：2026年 08月 23日 星期日 19:03:12 CST。
- 方法：独立重做式全查——不采信档案任何登记为事实，对档案覆盖的每个目录重新执行 `ls -l <路径> | cat -n`，逐条比对四项：名称、字节数、mtime、层级归属。计数一律用 cat -n 工具序号（首行"总计"占序号 1，条目数＝末行序号减 1），禁止人工逐行点数。
- 比对范围：档案全部六节，含未探索占行核对（存在性与拼写）、第 5 节旧树零差异声称的重验、第 6 节数量分解式的验算。
- 排除范围（按任务书）：rz 标记扫描、generic 与 42 上游平台内部、mt7622/23/29 内部、外围四目录内部、编译面与内容层。
- 判定规则：以仓库当次状态为裁判；差异逐条登记（档案行号＋档案原文＋当次实测＋判定）；无差异的节写明条目数证据链。
- 本记录只产登记，不修改被审档案；订正由主会话决策。

## 1. 分节比对记录

### 2.1 档案第 2 节（target 总树节）比对

当次证据：`ls -l target | cat -n`，输出末行序号 8，条目数＝8−1＝7。

逐条比对（档案 38–53 行 vs 当次输出）：
- Config.in：档案"文件 2862 字节 mtime 6月 28 23:01"，实测 `-rw-rw-r-- … 2862 6月 28 23:01 Config.in`——一致。
- Makefile：档案"文件 931 字节 mtime 6月 28 23:01"，实测 `931 6月 28 23:01 Makefile`——一致。
- 五个子目录 imagebuilder/、linux/、llvm-bpf/、sdk/、toolchain/：名称与层级归属一致。
- 档案声称"成员共 7 个：直接文件 2 个，子目录 5 个"：与序号计数 7 一致。
- 档案旁证"`linux` 目录硬链接数为 46"：实测 linux 目录行硬链接数字段为 46——一致。

**结论：本节已全查无差异（条目数 7＝末行序号 8－1，与档案登记一致）。**

### 2.2 档案第 3 节（linux 平台层节）比对

当次证据：`ls -l target/linux | cat -n`，输出末行序号 46，条目数＝46−1＝45。

逐项比对（档案 56–109 行 vs 当次输出）：
- Makefile：档案"文件 392 字节 mtime 6月 28 23:01"，实测 `-rw-rw-r-- … 392 6月 28 23:01 Makefile`——一致。
- 平台目录计数：目录条目占序号 2–23（22 个）与 25–46（22 个），合计 44 个；加 Makefile 共 45 条目，与档案声称"成员共 45 个：Makefile 1 个＋平台目录 44 个"一致。
- 平台名单逐个核对：档案树列出的 44 个目录名（airoha…zynq，含 generic 与 mediatek）与当次输出名称集合完全相同，无多出、无缺失、拼写逐字一致。
- 未探索占行核对（generic ＋ 42 上游平台）：44 个目录全部在本输出可见且拼写正确——generic 存在（序号 15）、其余 42 个上游平台目录存在（含 airoha、apm821xx、archs38、armsr、at91、ath79、bcm27xx、bcm47xx、bcm4908、bcm53xx、bmips、d1、gemini、imx、ipq40xx、ipq806x、ixp4xx、kirkwood、lantiq、layerscape、loongarch64、malta、mpc85xx、mvebu、mxs、octeon、omap、pistachio、qoriq、qualcommax、ramips、realtek、rockchip、sifiveu、siflower、starfive、stm32、sunxi、tegra、uml、x86、zynq）。
- 档案计数核对段声称"平台目录共 44 个＝mediatek 1＋generic 1＋其余 42"：与序号计数一致。

**结论：本节已全查无差异（条目数 45＝末行序号 46－1，与档案登记一致）。**

### 2.3 档案第 4.1 节（mediatek 根层）比对

当次证据：`ls -l target/linux/mediatek | cat -n`，输出末行序号 14，条目数＝14−1＝13。

逐项比对（档案 116–135 行 vs 当次输出）：
- Makefile：档案"文件 565 字节 mtime 6月 28 23:01"，实测 `565 6月 28 23:01 Makefile`——一致。
- modules.mk：档案"文件 4364 字节 mtime 6月 28 23:01"，实测 `4364 6月 28 23:01 modules.mk`——一致。
- 11 个子目录名称集合：base-files、dts、files、files-6.6、filogic、filogic_a73、image、mt7622、mt7623、mt7629、patches-6.6——与档案树完全一致，无多出、无缺失。
- 层级归属：全部为 mediatek 直接子目录——一致。
- 未探索占行核对（mt7622/mt7623/mt7629 三历史平台）：三目录在本输出可见且拼写正确（序号 11、12、13），目录占一行不进内部的处理与档案一致。
- 档案多副本现象标注段（135 行）声称 filogic/filogic_a73 与 dts/files-6.6 并存位置：对应目录均在输出可见——现象成立。

**结论：本节已全查无差异（条目数 13＝末行序号 14－1，与档案登记一致）。**

### 2.4 档案第 4.2 节（base-files 子树）比对

当次证据：`ls -l target/linux/mediatek/base-files`、`…/base-files/etc`、`…/etc/init.d`＋`…/etc/uci-defaults`（多参数一次输出，每段自带标题与"总计"行）、`…/base-files/lib`＋`…/lib/preinit`＋`…/base-files/sbin`，七层全部实测。

逐项比对（档案 137–158 行 vs 当次输出）：
- 根层：etc、lib、sbin 三目录——与档案树一致。
- etc 层：init.d 目录＋inittab 106 字节＋uci-defaults 目录——一致。
- init.d：pppq-ebl.init 250 字节 mtime 6月 28 23:01——一致。
- uci-defaults：99_fwenv-store-ethaddr.sh 590 字节 mtime 6月 28 23:01——一致。
- lib/preinit：05_set_preinit_iface 775 字节、07_trigger_fip_scrubbing 364 字节，均 mtime 6月 28 23:01——一致。
- sbin：mt76_sns_dump.sh 3102 字节、rsno-off.sh 714 字节，均 mtime 6月 28 23:01——一致。
- 文件计数：pppq-ebl.init、inittab、99_fwenv-store-ethaddr.sh、05_set_preinit_iface、07_trigger_fip_scrubbing、mt76_sns_dump.sh、rsno-off.sh 共 7 个——与档案"文件 7 个"一致；目录 7 个（etc、init.d、uci-defaults、lib、preinit、sbin 及根）亦一致。
- 已到叶子：各末端目录条目数与档案登记一一对应，无未登记条目。

**结论：本节已全查无差异（7 文件逐条核对一致，目录层级一致）。**

### 2.5 档案第 4.3 节（dts 主设备树目录）比对

当次证据：`ls -l target/linux/mediatek/dts | cat -n`，输出末行序号 143，条目数＝143−1＝142；输出中全部条目均为普通文件（`-rw-r--`），无子目录——与档案"一层到底，无子目录"一致。

逐条比对方式：档案 166–307 行的 142 条清单与当次输出的序号 2–143 逐条对齐（两侧同为 ls 排序），每条核对名称、字节数、mtime 三项。结果：142 条全部一致，包括四个特殊时点条目——mt7988d-tplink-tl-7dr7230-v1.dts（909 字节，7月 1 12:06）、mt7988d-tplink-tl-7dr7230-v2.dts（690 字节，7月 1 12:06，档案标【本设备 DTS】，本设备 DTS 在列属实）、mt7988d-tplink-tl-7dr7250-v1.dts（1062 字节，7月 1 12:06）、mt7988d-tplink-tl-7dr-common.dtsi（6276 字节，7月 3 23:17）；其余 138 条均 mtime 6月 28 23:01，字节数逐条相符（含最大文件 mt7986a-bananapi-bpi-r3-mini.dts 22634 等）。无多出、无缺失、无字节数或 mtime 不符。

SoC 前缀分段计数复核（按当次输出序号段）：mt7622 系＝序号 2–30 共 29；mt7623 系＝31–33 共 3；mt7629 系＝34–37 共 4；mt7981a 系＝38–43 共 6；mt7981b 系＝44–95 共 52；mt7986a 系＝96–126 共 31；mt7986b 系＝127–131 共 5；mt7987a 系＝132 共 1；mt7988 系＝133–143 共 11。合计 29＋3＋4＋6＋52＋31＋5＋1＋11＝142——与档案声称的分段数逐项相同。

**结论：本节已全查无差异（142 文件＝末行序号 143－1，逐条一致，分段计数一致）。**

### 2.6 档案第 4.4 节（files 子树）比对

当次证据：`ls -l target/linux/mediatek/files`、`…/drivers`＋`…/drivers/leds`、`…/drivers/net`＋`…/net/phy`、`…/phy/rtk`、`…/rtk/rtl8367c`、`…/rtl8367c/include`，八层全部实测。

层级与计数比对：
- files 根层：仅 drivers 目录——与档案一致。
- drivers：leds＋net 两目录——一致。
- leds：leds-smartrg-system.c 5262 字节——一致（1 文件）。
- net：仅 phy 目录；net/phy：en8801sc.c 30025＋en8801sc.h 6994＋rtk 目录——直属文件 2 个，与档案一致。
- rtk：末行序号 7，条目数 6＝Makefile 2908＋modules.builtin 43＋rtl8367s.c 13267＋rtl8367s_dbg.c 17887＋rtl8367s_mdio.c 6881 共 5 文件＋rtl8367c 目录——与档案"直属文件 5＋rtl8367c 目录"一致。
- rtl8367c：末行序号 60，条目数 59＝58 个 .c＋include 目录——与档案"58 个 .c＋include/"一致。
- include：末行序号 63，条目数 62 个 .h——与档案"62 个 .h"一致。

逐条内容比对：58 个 .c（档案 330–387 行）与 62 个 .h（档案 389–450 行）逐条核对名称与字节数，全部相符；排序细节亦同（rtl8367c_asicdrv_acl 排在 rtl8367c_asicdrv 之前等 locale 排序现象两侧一致）。档案标注的"本树最大单文件"rtl8367c_reg.h 实测 1066571 字节——属实且确为该子树最大。

files 子树合计验算：1（leds）＋2（phy 直属）＋5（rtk 直属）＋58（rtl8367c）＋62（include）＝128——与档案声称"合计文件 128 个"一致。

**结论：本节已全查无差异（128 文件逐层逐条核对一致）。**

### 2.7 档案第 4.5 节（files-6.6 子树）比对

当次证据：`ls -l target/linux/mediatek/files-6.6`、`…/arch/arm64/boot/dts/mediatek | cat -n`、drivers 各层多参数 ls（drivers 根＋clk 两层＋mfd；net＋dsa；dsa/mxl862xx；ethernet 两层；mtk_hnat；mdio＋phy；airoha 两层；mtk 两层；rtl8261n 两层；usb＋wireless＋wifi_utility）、`ls -lR …/include | cat -n`、`…/net`＋`…/net/dsa`，全部到叶子。

#### 4.5.1 arch/arm64/boot/dts/mediatek
当次输出末行序号 76，条目数＝76−1＝75——与档案"75 个"一致。档案 465–539 行 75 条清单与当次输出序号 2–76 逐条对齐核对名称与字节数，全部相符（含 mt7981.dtsi 22360、mt7987.dtsi 22740、mt7988a.dtsi 44075 等）。档案声称"本目录无 7dr 系列 7dr7230/7dr7250/7dr7299 设备文件"——当次全量输出中无任何 7dr 文件名，属实。

#### 4.5.2 drivers
- drivers 根层：clk、mfd、net、nvmem、pinctrl、usb 六目录——与档案树一致。
- clk/mediatek：5 文件（apmixed 4394、eth 2915、infracfg 12199、mcusys 1384、topckgen 13050）——一致。
- mfd：airoha-an8855.c 7676——一致。
- net/dsa 直属 4（an8855.c 65718、an8855.h 29963、an8855_nl.c 6697、an8855_nl.h 844）＋mxl862xx 末行序号 9＝条目数 8（Kconfig 212、Makefile 127、api.h 56126、mxl862xx.c 123621、cmd.h 11312、mxl862xx.h 2391、host.c 4289、host.h 171）——一致。
- ethernet/mediatek 直属 4（dbg.c 74748、dbg.h 13731、reset.c 2199、reset.h 1037）＋mtk_hnat 9 条逐项一致（hnat.c 30000、hnat_debugfs.c 96521、hnat.h 37183、hnat_mcast.c 9192 mtime 7月1 15:16、hnat_mcast.h 1726、hnat_nf_hook.c 97236 mtime 8月5 00:59、hnat_stag.c 1584、Makefile 227、nf_hnat_mtk.h 6468）；mtk_hnat 目录条目本身 mtime 8月 5 00:59 亦与档案登记一致。
- mdio：mdio-an8855.c 2786——一致。
- phy 直属 8（air_an8855.c 7803、air_en8811h_api.c 46003、air_en8811h_api.h 3142、air_en8811h_fw.h 921859【大文件标注属实】、air_en8811h.h 4203、air_en8811h_main.c 12573、an8801.c 46302、an8801.h 5966）——一致。
- airoha/an8855 13 条逐项一致（an8855.c 37889 至 Makefile 221）。
- mtk/mt753x 末行序号 26＝20 文件，逐项一致（Kconfig 69 至 mt753x_vlan.h 881）。
- rtl8261n 直属 16（error.h 10398 至 type.h 1793）＋construct 2（conf_rtl8261n_c.c 157202、conf_rtl8264b.c 235198）——一致。
- net/usb 4（cdc_mbim.c 20105、cdc_ncm.c 63059、qmi_wwan.c 57959、rndis_host.c 22472）——一致。
- wireless/wifi_utility 3（Makefile 70、mt_wifi_mtd.c 1858、pci_mediatek_rbus.c 9764）——一致。
- nvmem：an8855-efuse.c 1674——一致。
- pinctrl/mediatek 2（pinctrl-mt7987.c 33252、pinctrl-mt7988.c 58564）——一致。
- usb/host 14 条逐项一致（unusual-declaration.h 1013 至 xhci-mtk-vrt-vref.c 4101）。
- drivers 合计验算：5＋1＋(4＋8)＋(4＋9)＋1＋(8＋13＋20＋16＋2)＋4＋3＋1＋2＋14＝115——与档案声称一致。

#### 4.5.3 include
递归列出共八段：dt-bindings/clock（mediatek,mt7987-clk.h 6254）、dt-bindings/reset（mediatek,mt7987-resets.h 316）、linux/mfd（airoha-an8855-mfd.h 1192）、net（ra_nat.h 20442）、uapi/linux/mtk_nl80211_inc（mtk_vendor_nl80211.h 133514）、uapi/linux/wapp（mt_wlan_cmm_oid.h 3074、wapp_cmm_type.h 34778）——文件合计 8 个，层级与字节数全部与档案一致。

#### 4.5.4 net
net/dsa 下 tag_mxl862xx_8021q.c 2926＋tag_mxl862xx.c 4393 共 2 文件——与档案一致。

files-6.6 子树合计验算：75＋115＋8＋2＝200——与档案声称一致。

**结论：本节已全查无差异（200 文件逐层逐条核对一致）。**

### 2.8 档案第 4.6 节（filogic 子树）比对

当次证据：`ls -l target/linux/mediatek/filogic`＋base-files＋etc＋lib 四层、board.d＋config＋hotplug.d 一批、hotplug.d 四个子目录一批、init.d＋uci-defaults＋preinit＋upgrade 一批，全部到叶子。

层级与计数比对：
- 根层：base-files 目录＋config-6.6 14319＋target.mk 411 共 2 直属文件——与档案一致。
- base-files 下各层：board.d 5 文件、config 1（fstab 190）、hotplug.d 四子目录各 1／2／1／1 共 5、init.d 1（bootcount 735）、uci-defaults 1（05_fix-compat-version 147）、preinit 4、upgrade 3——目录结构与档案树一致。
- base-files 合计验算：5＋1＋5＋1＋1＋4＋3＝20；加根层 2＝子树合计 22——与档案声称一致。

**差异登记（本审查发现的第一处差异）**：
- 档案位置与原文：01-target.md 第 737 行 `│   │   │   ├── 01_leds                      6146 字节 mtime 7月 1 12:06`。
- 当次实测输出：`-rw-rw-r-- 1 rz rz 6146  7月  1 12:12 01_leds`（路径 target/linux/mediatek/filogic/base-files/etc/board.d/01_leds）。
- 判定：字节数 6146 一致；mtime 档案登记为 7月 1 12:06，实测为 7月 1 12:06 之外的 12:12——以仓库当次状态为裁判，**档案该条目 mtime 登记有误**。旁证：同目录 board.d 目录自身 mtime 亦为 7月 1 12:12，与文件最后修改时点互证；同目录 02_network 实测确为 7月 1 12:06，说明该目录存在两种时点，档案疑似将相邻条目时点误写到本条目。影响仅限该条目 mtime 字段，不涉及名称、字节数、计数与层级。

其余逐条内容比对：config-6.6、target.mk、02_network（8993，7月 1 12:06）、03_gpio_switches 427、04_defaults 213、05_compat-version 248、fstab 190、11-mt76-caldata 558、05-wifi-migrate 1202、11_fix_wifi_mac 7283、iface 与 usb 两处 30-ext-devices-rps-setting 各 694、bootcount 735、05_fix-compat-version 147、preinit 四条（328／538／1120／835）、upgrade 三条（mtk_mmc.sh 3127、mtk_nand.sh 6565、platform.sh 5600 mtime 7月 1 12:06）——名称、字节数、mtime 全部一致。

**结论：本节发现 1 处差异（01_leds mtime），其余全查无差异（22 文件计数一致）。**

### 2.9 档案第 4.7 节（filogic_a73 子树）比对

当次证据：`ls -l target/linux/mediatek/filogic_a73`＋base-files＋etc 三层一批；board.d＋config＋firmware＋ieee80211 一批；iface＋usb＋init.d＋uci-defaults 一批；lib＋preinit＋upgrade 一批；upgrade/keep.d 单独一批——全部到叶子。

层级与计数比对：
- 根层：base-files 目录＋config-6.6 14491（mtime 8月 4 05:16）＋target.mk 655（mtime 7月 1 12:12）共 2 直属文件——与档案一致。
- base-files 下：board.d 5、config 1、hotplug.d 四子目录 2／2／2／1 共 7、init.d 1、uci-defaults 2、preinit 5、upgrade 含 keep.d 子目录（1）＋直属 3——目录结构与档案树一致。
- 计数验算：5＋1＋7＋1＋2＋5＋4＝26（base-files）；加根层 2＝子树合计 28——与档案声称一致。

逐条内容比对（名称／字节数／mtime 三项）：01_leds 3334（7月 1 12:12）、02_network 6389（7月 3 23:16）、03_gpio_switches 133、04_defaults 131、05_compat-version 142、fstab 190、10-mt7992-e2p 1930（7月 2 22:38）、11-mt76-caldata 143、05-wifi-migrate 1202、11_fix_wifi_mac 604、30-ext-devices-rps-setting 693（iface）、80-fix-netmask 1096（7月 1 12:06）、30-ext-devices-rps-setting 693（usb）、bootcount 158、05_fix-compat-version 67、99-restore-check 2133（7月 1 12:06）、preinit 五条（746 7月1 12:12／446／148／688／3446 7月2 22:38）、keep.d/tl-7dr7230-persist 127（7月 1 12:06）、mtk_mmc.sh 3127（7月 3 20:44）、mtk_nand.sh 6565（7月 3 20:44）、platform.sh 1969（7月 1 12:12）——全部与档案登记一致。

档案标注"keep.d/tl-7dr7230-persist 为本子树独有文件"：实测该文件存在且为 filogic 子树所无（2.8 节 filogic 实测 upgrade 下无 keep.d）——现象成立。

**结论：本节已全查无差异（28 文件逐条核对一致）。**

### 2.10 档案第 4.8 节（image 目录）比对

当次证据：`ls -l target/linux/mediatek/image | cat -n`，输出末行序号 9，条目数＝9−1＝8；全部为普通文件，无子目录——与档案"一层到底，无子目录"一致。

逐条比对：Config.in 1865、filogic_a73.mk 12787（mtime 8月 5 00:59）、filogic.mk 66479、gen_scatterfile.sh 2127（权限 `-rwxrwxr-x`，档案"（可执行）"标注属实）、Makefile 4599、mt7622.mk 16670、mt7623.mk 7458、mt7629.mk 2404——名称、字节数、mtime 全部与档案一致。

**结论：本节已全查无差异（8 文件＝末行序号 9－1，逐条一致）。**

### 2.11 档案第 4.9 节（patches-6.6 目录）比对

当次证据：`ls -l target/linux/mediatek/patches-6.6 | cat -n` 单次全量输出，末行序号 326，条目数＝326−1＝325；全部为普通文件，无子目录——与档案"一层到底"及"总数 325"一致。

比对方式：档案第一半（852–976 行，125 条）对应当次输出序号 2–126；档案第二半（984–1183 行，200 条）对应序号 127–326。两侧同为 ls locale 排序，逐条对齐核对名称与字节数。结果：**325 条全部一致**，包括：
- 三个特殊时点条目：340-mtd-spinand-Support-dosilicon.patch（13164 字节，mtime 8月 5 00:58）、999-2775-rz-net-ethernet-mtk_eth_soc-restore-max-mtu-init-in-mtk_add_mac.patch（1868 字节，mtime 8月 4 11:01，档案标【文件名带 rz 前缀段】属实）、9993.patch（9788 字节，mtime 8月 5 00:58）——均一致；
- 无连字号编号文件的穿插位置：9991（序号 151，介于 999-1723 与 999-2000 之间）、9992（序号 250，介于 999-2903 与 999-3000 之间）、9993（序号 291，介于 999-3067 与 999-4100 之间）、9994～9998／99999／9999（序号 293–299）——与档案登记顺序逐一相符；
- 同号双补丁先后次序（如两个 250、两个 340、两个 730 系列内 999-2700/2701/2702/2730/2746/2747 成对出现）——两侧一致。

分段计数复核（按当次输出序号）：999-17xx 系列序号 127–150 共 24；9991 一个；999-20xx 序号 152–157 共 6；21xx 序号 158–162 共 5；26xx 序号 163–170 共 8；27xx（2700–2776）序号 170–246 共 77；2800 一个；2903 一个；9992 一个；30xx 序号 251–290 共 40；9993 一个；4100 一个；9994–9998 五个；99999 一个；9999 一个；999-主题系列序号 300–326 共 27（clk 4＋cpufreq 5＋dual-boot 3＋fitblk 1＋pcie 4＋pinctrl 1＋serial 1＋spi 1＋spi-nand 2＋spi-nor 2＋tphy 3，逐项与档案分解相同）。两半合计 125＋200＝325——与档案声称及总序号计数一致。

**结论：本节已全查无差异（325 文件＝末行序号 326－1，逐条一致，分段计数一致）。**

### 2.12 档案第 5 节（与旧测绘零差异声称）重验

当次证据：`grep -n "\[target" tmp/ai-sessions/20260822-全仓库目录树.txt` 命中 1116 行，全量落盘为工作底稿 `tmp/ai-sessions/仓库目录档案/20260823-target审查-旧树target行提取.txt`（旧树行号 34522–35637）；随后对该底稿做三段核对。

**第一段：根条目（档案声称 2 行）——成立。**
- 底稿序号 1（旧树行 34522）：`target/ （深度 0，直接文件 2，子目录 5）`——与本审查 2.1 节实测（7 成员＝2 文件＋5 目录）一致。
- 底稿序号 4（旧树行 34525）：`linux/ （深度 1，直接文件 1，子目录 44）`——与本审查 2.2 节实测（45 成员＝Makefile＋44 平台）一致。

**第二段：linux 平台层与外围四目录（档案声称 46 行）——行数声称与可复现口径不符，登记如下。**
- 可复现计数一：以路径仅一段的模式提取 `[target/linux/<单段>]`，得末行序号 44＝平台层 44 行，名称集合与本审查 2.2 节实测完全相同；mediatek 行"直接文件 2，子目录 11"亦与 2.3 节实测一致。
- 可复现计数二：外围四目录行共 4 行（imagebuilder 旧树行 34523、llvm-bpf 35632、sdk 35633、toolchain 35636），均存在且拼写正确。
- 按档案字面口径"linux 平台层（44 平台）＋外围四目录（4）"应为 48 行，档案写 46；46 恰等于"42 个未探索上游平台＋4 外围"，即不含 generic 与 mediatek 两行的口径。档案未给出其当次 grep 命令原文，两种解释中后者数字可复现。判定：**该行数为对照过程的口径描述问题（字面口径与数字不一致），不构成数据错误**；是否订正表述由主会话裁定。

**第三段：mediatek 全子树（档案声称 121 行）——成立，且逐条计数比对通过。**
- 提取模式 `[target/linux/mediatek` 得末行序号 121＝121 条，与档案声称一致。
- 构成：非历史条目 95 条（底稿序号 1–94 加 patches-6.6 序号 121）＋历史平台条目 26 条（mt7622 序号 95–105 共 11、mt7623 序号 106–113 共 8、mt7629 序号 114–120 共 7）——与档案"95 条非历史＋其余 26 条为三历史平台内部条目"一致。
- 95 条非历史条目逐一核对"直接文件数＋子目录数"与本审查当次 ls 实测：全部一致。关键抽样点全部复核属实：dts 142／0 子目录；patches-6.6 325／0；image 8／0；rtl8367c 58＋include 子目录、include 62；files-6.6 boot/dts/mediatek 75；mt753x 20；mtk_hnat 9；usb/host 14；filogic upgrade 3 文件无 keep.d、filogic_a73 upgrade 3 文件含 keep.d 子目录（keep.d 1 文件）。

**零差异结论重验结果**：在旧树的目录级统计口径内（每目录直接文件数＋子目录数），旧树与本档案实测无任何差异——档案第 5 节结论经独立重验成立。本审查发现的 filogic/board.d/01_leds mtime 差异属于档案自身抄录错误（见 2.8 节），与旧树无关，不推翻此结论。

**总账附注**：1116 行总命中＝根 1＋linux 根 1＋44 平台段 985 行（其中 mediatek 段 121、其余 43 平台段 864，均属排除范围）＋外围段 8 行（imagebuilder 2＋llvm-bpf 1＋sdk 3＋toolchain 2，内部行属排除范围）——构成完整，无来历不明行。

### 2.13 档案第 6 节（自我声明节数量分解式）验算

用本审查各节实测结果对档案声称的数量逐项验算。

**目录节点 147＝5＋44＋98**：
- target 层子目录 5（imagebuilder、linux、llvm-bpf、sdk、toolchain）：本审查 2.1 节实测确认。
- linux 平台层 44：本审查 2.2 节以 cat -n 序号实测确认。
- mediatek 子树 98：按本审查各节下钻实测重数——mediatek 根 1＋直接子目录 11（4.1 节）＋base-files 内部 6（2.4 节）＋files 内部 7（2.6 节）＋files-6.6 内部 44（2.7 节：arch 链 5＋drivers 链 26＋include 链 11＋net 链 2）＋filogic 内部 14（2.8 节）＋filogic_a73 内部 15（2.9 节，含 keep.d）＝1＋11＋6＋7＋44＋14＋15＝98。其中非历史展开节点 95（根 1＋非历史内部 94，与旧树 95 条非历史条目同口径互证）、三历史平台占行 3。
- 合计 5＋44＋98＝147——验算通过。
- 口径注记：该计数含 mediatek 根自身，不含 target/ 与 linux/ 根自身——口径特殊但前后自洽（98 的构成与旧树 121 条的拆分逻辑互相咬合）。

**未探索占行 50＝外围 4＋generic 1＋上游 42＋历史 3**：
- 外围四目录存在（2.1 节实测）；generic 与 42 上游平台存在且拼写正确（2.2 节实测，44 目录全列核对）；mt7622/23/29 存在（2.3 节实测）——4＋1＋42＋3＝50，验算通过。

**文件条目 865＝2＋1＋862**：
- target 根层 2（Config.in、Makefile）：2.1 节实测。
- linux 层 1（Makefile）：2.2 节实测。
- mediatek 内 862 分项逐项与本审查实测比对：mediatek 根层 2（2.3 节）＋base-files 7（2.4 节）＋dts 142（2.5 节，末行序号 143−1）＋files 128（2.6 节，分层验算）＋files-6.6 200（2.7 节，75＋115＋8＋2）＋filogic 22（2.8 节）＋filogic_a73 28（2.9 节）＋image 8（2.10 节，末行序号 9−1）＋patches-6.6 325（2.11 节，末行序号 326−1）＝862——九个分项逐一吻合。
- 合计 2＋1＋862＝865——验算通过。

**辅助交叉核对声称复核**：档案称"patches-6.6 的 325 由人工点数与 ls −1 | wc −l 双路一致"——本审查以 cat -n 序号第三路复测同为 325，三路一致；其余声称与本审查实测无冲突。

**结论：第 6 节数量分解式经独立重算全部成立（147／50／865／862 及九个分项无一不符）。**

## 3. 审查总结论

### 3.1 完成情况

档案全部六节重做完毕：第 1 节（文件头）核对其基准日期格式、口径声明与深度分档描述，与实际执行内容相符（该节无可比数据）；第 2 至第 6 节全部独立重测并逐条比对。

比对总量：
- 文件条目 865 个全部逐条比对（名称／字节数／mtime 三项），无一遗漏；
- 目录节点 147 个全部核对层级归属；
- 未探索占行 50 个全部核对存在性与拼写；
- 旧树对照：提取底稿 1116 行，mediatek 段 121 条逐条计数比对，根条目 2 行、平台层 44 行、外围 4 行逐一核对。

### 3.2 差异清单（全部）

| 序号 | 位置 | 档案原文 | 当次实测 | 判定 |
|---|---|---|---|---|
| 1 | 第 4.6 节树内，档案 737 行 | `01_leds　6146 字节 mtime 7月 1 12:06` | `ls -l` 输出 `6146 7月 1 12:12 01_leds`（target/linux/mediatek/filogic/base-files/etc/board.d/01_leds） | **mtime 抄录错误**（唯一实质差异）。字节数正确；同目录 board.d 目录自身 mtime 亦为 7月 1 12:12 可互证；疑似将相邻条目时点误写 |
| 2 | 第 5 节，档案 1196 行 | "linux 平台层与外围四目录（46 行）" | 平台层 44 行＋外围四目录 4 行＝48 行（字面口径）；46 恰等于"42 未探索上游＋4 外围"口径 | **口径表述与数字不一致**，不构成数据错误；档案未留 grep 原文无法完全复现其口径，是否订正由主会话裁定 |

除上述两处外，其余全部登记项与仓库当次状态一致。

### 3.3 范围外发现

- 档案声称范围内漏登的文件或目录：未发现（每个实测目录的条目集合均与档案一致，无多出对象）。
- 该标未探索却标错的对象：未发现（generic、42 上游、三历史平台、外围四目录的分档标注与实际处理一致）。
- 树形断裂或层级错位：未发现（档案树的每个条目位置与本审查实际下钻路径一致）。
- 建造者返回消息曾自述"三个 4.5.x 子小节"而实为四个：本审查核实档案文本本身 4.5.1–4.5.4 四小节齐全、内容完整无缺漏——该错误仅在返回消息的自述中，不在档案文本内。
- 档案第 6 节失误记录声称的两处返工均已修复：本审查在 4.5.2 节未见树截断残留，数量声明即为修正后的 147／50——声明与文本状态相符。
- 待主会话裁定事项：上述差异表序号 2 的"46 行"表述是否订正。

### 3.4 过程异常

- 全程无工具调用被命令守卫拦截；无并行工具调用；每次 Edit 前后均执行 Read 确认。
- 工作底稿 `20260823-target审查-旧树target行提取.txt`（1116 行）以 grep 重定向生成于本目录，供分段 Read 使用，属本审查的过程产物，非永久保留物。
- 本审查基准时刻 2026-08-23 19:03:12 CST，全部 ls 与 grep 输出为当次采集；此后 target/ 若有增删改，本记录相应失效。

## 4. 订正登记

主会话授权对 01-target.md 两处订正（仅限此两处）。每处先复核、证据落盘、后改、再登记。

### 4.1 订正一：第 4.6 节树内 filogic/board.d/01_leds 的 mtime（档案 737 行）

**复核证据**（当次 `ls -la target/linux/mediatek/filogic/base-files/etc/board.d/ | cat -n` 全量输出）：
- 序号 2：`drwxrwxr-x 2 rz rz 4096  7月  1 12:12 .`——board.d 目录自身 mtime 7月 1 12:12；
- 序号 3：`drwxrwxr-x 7 rz rz 4096  6月 28 23:01 ..`——etc 层；
- 序号 4：`-rw-rw-r-- 1 rz rz 6146  7月  1 12:12 01_leds`——**实测 mtime 7月 1 12:12**，字节数 6146 不变；
- 序号 5：`-rw-rw-r-- 1 rz rz 8993  7月  1 12:06 02_network`；
- 序号 6–8：03_gpio_switches／04_defaults／05_compat-version 均 6月 28 23:01。
目录自身时点（12:12）与 01_leds 文件时点一致互证，确认本审查差异表序号 1 的判定成立。

**原表述**（737 行）：`│   │   │   ├── 01_leds                      6146 字节 mtime 7月 1 12:06`
**新表述**（737 行）：`│   │   │   ├── 01_leds                      6146 字节 mtime 7月 1 12:12`
仅改 mtime 字段 12:06→12:12；缩进、树形符号、字节数不动。

### 4.2 订正二：第 5 节对照段行数口径（档案 1196 行）

**复核证据**（当次对底稿 `20260823-target审查-旧树target行提取.txt` 的三次计数）：
1. `grep -c "\[target/linux/[a-z0-9]*\]"` 底稿 → 输出 `44`：linux 平台层单段路径共 44 行；
2. `grep "\[target/linux/generic\]$\|\[target/linux/mediatek\]$" 底稿 | cat -n` → 输出 2 行（旧树行 34814 generic、35062 mediatek）：其中 generic 与 mediatek 各占 1 行，故未探索上游平台为 44−2＝42 行；
3. `grep "\[target/\(imagebuilder\|sdk\|toolchain\|llvm-bpf\)\]$" 底稿 | cat -n` → 输出 4 行（旧树行 34523 imagebuilder、35632 llvm-bpf、35633 sdk、35636 toolchain）：外围四目录 4 行。

**构成判定**：42（未探索上游）＋4（外围四目录）＝46，与档案所写数字吻合；generic 与 mediatek 两行不在该段内——mediatek 由同句第三段"mediatek 全子树（121 行）"单独对照，generic 的名称集合核对由第一段 linux 根条目处"44 个平台名逐一比对"覆盖。原表述"linux 平台层与外围四目录（46 行）"的字面口径（44 平台＋4 外围＝48）与数字不符，实际口径为 42＋4。

**原表述**（1196 行）：`linux 平台层与外围四目录（46 行）`
**新表述**（1196 行）：`42 个未探索上游平台目录与外围四目录（46 行；不含 generic 与 mediatek——后者由下一段单独对照，前者的名称集合已在 linux 根条目处的 44 平台名逐一比对中覆盖）`

### 4.3 执行确认

- 订正一：01-target.md 737 行已按新表述写入，写后 Read（732–743 行）验证——737 行 mtime 已为 `7月 1 12:12`，738 行 02_network 保持 `7月 1 12:06`，其余行未动。
- 订正二：01-target.md 1196 行已按新表述写入，写后 Read（1194–1201 行）验证——口径与数字一致（42＋4＝46），同句其余部分（35917 行、2 行、121 行等）未动。
- 两处之外被审档案无任何其他改动（总行数仍为 1229）。
