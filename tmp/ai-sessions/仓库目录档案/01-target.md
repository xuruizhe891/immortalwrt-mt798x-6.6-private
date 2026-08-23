# 仓库目录档案 01：target/

## 1. 文件头

**性质**：本册是 target/ 目录的完整结构档案——目录树＋每目录文件清单。是测绘不是探索：每个对象在哪、叫什么、多大，逐字登记。读者是不带任何上下文的人，看完本册不看仓库也知道 target/ 下有什么。

**范围声明**：
- 只测结构本体：目录树与文件清单（名称＋字节数＋mtime）。
- 不登记文件行数，不读文件内容，不做内容判断。
- 不做 rz 标记扫描（修改痕迹另有登记处）。
- 不做编译归属/编译面分析（内容层已由《target 目录使用手册》覆盖，本册只在指引中指向它）。

**基准日期**：2026 年 08 月 23 日（当次 date 实测输出：`2026年 08月 23日 星期日 17:57:32 CST`）。文中全部 mtime 均为截至该日快照，仅表明时点，不作论证依据。

**口径声明**：
- 测绘方式：逐层 `ls -l` 全量输出，一层看完再进下一层；不用 find 递归拍平。
- 目录节点：名称一行；目录自身的字节数无意义，不登记。
- 文件条目：名称＋字节数＋mtime，从当次 ls -l 输出逐字复制；ls -l 对六个月内的 mtime 省略年份，本册按其原样登记（如 `6月 28 23:01`，年份即基准年 2026）。
- 同名/多副本现象：就地标注现象与另一处位置，只记现象不分析。
- 负结论（"不存在/没有"类）：换至少一条路径再验一次后才允许写下。

**深度分档声明**：
- 全展开档：`target/linux/mediatek/` 展开到叶子并附文件清单；其下 mt7622/、mt7623/、mt7629/ 三个子目标除外（未探索-历史平台，非本设备子目标，目录占一行不进内部）。
- 本体登记档：target/ 根层直接文件全部登记；target/linux/Makefile 登记。
- 未探索档（目录占一行，不进内部）：
  - `target/linux/generic/`——未探索-公共层（其补丁与配置参与 mediatek 构建，本轮不测）；
  - target/linux/ 下其余 42 个平台目录——未探索-上游平台；
  - `target/imagebuilder/`、`target/sdk/`、`target/toolchain/`、`target/llvm-bpf/`——未探索-外围骨架。

**相关文档指引**：
- `tmp/ai-sessions/仓库目录档案/20260823-target目录使用手册.md`——target 内容层产物（编译面状态、专项验证、深坑矛盾）。本册不登记内容层，需要者去手册。
- `tmp/ai-sessions/20260822-全仓库目录树.txt`——2026-08-22 全仓目录树原始数据（约 4MB）。仅作查漏对照线索：本册登记一律当次实测，不得照抄；实测与其不一致处登记进第 5 节。
- 形态参照：`tmp/ai-sessions/追溯库/20260716v6-7992.c区域1-第1-4040行.md` 第 762-862 行（公共链 2.2 调用树）——本册树的画法学自该段（节点一行带锚点、分支线完整、节点下挂注释、异常就地标注）。
- 注：tmp/ 下文件非永久保留物，以上路径仅作线索使用。

## 2. target 总树节

当次证据：`ls -l target`（2026-08-23）。根层成员共 7 个：直接文件 2 个，子目录 5 个。

```
target/
├── Config.in        文件 2862 字节 mtime 6月 28 23:01
├── Makefile         文件 931 字节 mtime 6月 28 23:01
├── imagebuilder/    未探索-外围骨架（目录占一行，不进内部）
├── linux/           平台层——本册主体，全展开见第 3、4 节
│   └── （1 个 Makefile ＋ 44 个平台目录，逐个登记见第 3 节；
│        mediatek 平台全展开见第 4 节）
├── llvm-bpf/        未探索-外围骨架（目录占一行，不进内部）
├── sdk/             未探索-外围骨架（目录占一行，不进内部）
└── toolchain/       未探索-外围骨架（目录占一行，不进内部）
```

旁证：`ls -l target` 中 `linux` 目录硬链接数为 46（= 2 ＋ 直接子目录数），与第 3 节实测的 44 个平台目录数吻合。


## 3. linux 平台层节

当次证据：`ls -l target/linux`（2026-08-23）。成员共 45 个：Makefile 1 个＋平台目录 44 个。

```
target/linux/
├── Makefile         文件 392 字节 mtime 6月 28 23:01
├── airoha/          未探索-上游平台
├── apm821xx/        未探索-上游平台
├── archs38/         未探索-上游平台
├── armsr/           未探索-上游平台
├── at91/            未探索-上游平台
├── ath79/           未探索-上游平台
├── bcm27xx/         未探索-上游平台
├── bcm47xx/         未探索-上游平台
├── bcm4908/         未探索-上游平台
├── bcm53xx/         未探索-上游平台
├── bmips/           未探索-上游平台
├── d1/              未探索-上游平台
├── gemini/          未探索-上游平台
├── generic/         未探索-公共层（其补丁与配置参与 mediatek 构建，本轮不测）
├── imx/             未探索-上游平台
├── ipq40xx/         未探索-上游平台
├── ipq806x/         未探索-上游平台
├── ixp4xx/          未探索-上游平台
├── kirkwood/        未探索-上游平台
├── lantiq/          未探索-上游平台
├── layerscape/      未探索-上游平台
├── loongarch64/     未探索-上游平台
├── malta/           未探索-上游平台
├── mediatek/        本设备平台——全展开见第 4 节
├── mpc85xx/         未探索-上游平台
├── mvebu/           未探索-上游平台
├── mxs/             未探索-上游平台
├── octeon/          未探索-上游平台
├── omap/            未探索-上游平台
├── pistachio/       未探索-上游平台
├── qoriq/           未探索-上游平台
├── qualcommax/      未探索-上游平台
├── ramips/          未探索-上游平台
├── realtek/         未探索-上游平台
├── rockchip/        未探索-上游平台
├── sifiveu/         未探索-上游平台
├── siflower/        未探索-上游平台
├── starfive/        未探索-上游平台
├── stm32/           未探索-上游平台
├── sunxi/           未探索-上游平台
├── tegra/           未探索-上游平台
├── uml/             未探索-上游平台
├── x86/             未探索-上游平台
└── zynq/            未探索-上游平台
```

计数核对（人工逐行点数）：平台目录共 44 个＝mediatek 1（全展开）＋generic 1（未探索-公共层）＋其余 42（未探索-上游平台）；另有 Makefile 1 个。与第 2 节 `linux` 目录硬链接数 46（= 2＋44 子目录）互为旁证。


## 4. mediatek 全树节

当次证据：`ls -l target/linux/mediatek` 及逐层下钻输出（2026-08-23）。本节全展开到叶子；三个历史平台子目标除外。

### 4.1 mediatek 根层

```
target/linux/mediatek/
├── Makefile         文件 565 字节 mtime 6月 28 23:01
├── modules.mk       文件 4364 字节 mtime 6月 28 23:01
├── base-files/      平台基础文件层 → 见 4.2
├── dts/             主设备树目录（一层 142 文件）→ 见 4.3
├── files/           内核文件覆盖层 → 见 4.4
├── files-6.6/       内核文件覆盖层（6.6 专用）→ 见 4.5
├── filogic/         子目标 → 见 4.6
├── filogic_a73/     子目标 → 见 4.7
├── image/           镜像生成规则（一层 8 文件）→ 见 4.8
├── mt7622/          未探索-历史平台（非本设备子目标），目录占一行不进内部
├── mt7623/          未探索-历史平台（非本设备子目标），目录占一行不进内部
├── mt7629/          未探索-历史平台（非本设备子目标），目录占一行不进内部
└── patches-6.6/     平台内核补丁集（一层 325 文件）→ 见 4.9
```

多副本现象就地标注（只记现象）：`filogic/`、`filogic_a73/` 两子目标的 base-files 结构同名平行（etc 五同名子目录＋lib 两同名子目录，多数文件同名不同字节数）；`dts/` 与 `files-6.6/arch/arm64/boot/dts/mediatek/` 为两处设备树文件并存位置。

### 4.2 base-files 子树

当次证据：`ls -l target/linux/mediatek/base-files` 等三层下钻输出。

```
target/linux/mediatek/base-files/
├── etc/
│   ├── init.d/
│   │   └── pppq-ebl.init                 250 字节 mtime 6月 28 23:01
│   ├── inittab                           106 字节 mtime 6月 28 23:01
│   └── uci-defaults/
│       └── 99_fwenv-store-ethaddr.sh     590 字节 mtime 6月 28 23:01
├── lib/
│   └── preinit/
│       ├── 05_set_preinit_iface          775 字节 mtime 6月 28 23:01
│       └── 07_trigger_fip_scrubbing      364 字节 mtime 6月 28 23:01
└── sbin/
    ├── mt76_sns_dump.sh                  3102 字节 mtime 6月 28 23:01
    └── rsno-off.sh                       714 字节 mtime 6月 28 23:01
```

计数：文件 7 个，目录 7 个（etc、init.d、uci-defaults、lib、preinit、sbin 及根）。已到叶子。

### 4.3 dts 主设备树目录

当次证据：`ls -l target/linux/mediatek/dts`（2026-08-23）。一层到底，无子目录；文件共 142 个（人工逐行点数，按 SoC 前缀分段核对：mt7622 系 29＋mt7623 系 3＋mt7629 系 4＋mt7981a 系 6＋mt7981b 系 52＋mt7986a 系 31＋mt7986b 系 5＋mt7987a 系 1＋mt7988 系 11＝142）。本设备 DTS 在列：`mt7988d-tplink-tl-7dr7230-v2.dts`。

```
target/linux/mediatek/dts/
├── mt7622-buffalo-wsr-2533dhp2.dts                    2336 字节 mtime 6月 28 23:01
├── mt7622-buffalo-wsr-3200ax4s.dts                    2838 字节 mtime 6月 28 23:01
├── mt7622-buffalo-wsr.dtsi                            3819 字节 mtime 6月 28 23:01
├── mt7622-dlink-eagle-pro-ai-ax3200-a1.dtsi           6219 字节 mtime 6月 28 23:01
├── mt7622-dlink-eagle-pro-ai-m32-a1.dts               1181 字节 mtime 6月 28 23:01
├── mt7622-dlink-eagle-pro-ai-r32-a1.dts               1457 字节 mtime 6月 28 23:01
├── mt7622-elecom-wrc-2533gent.dts                    10104 字节 mtime 6月 28 23:01
├── mt7622-elecom-wrc-x3200gst3.dts                    7383 字节 mtime 6月 28 23:01
├── mt7622-linksys-e8450.dts                           2074 字节 mtime 6月 28 23:01
├── mt7622-linksys-e8450.dtsi                          6325 字节 mtime 6月 28 23:01
├── mt7622-linksys-e8450-ubi.dts                       1892 字节 mtime 6月 28 23:01
├── mt7622-netgear-wax206.dts                          9095 字节 mtime 6月 28 23:01
├── mt7622-reyee-ax3200-e5.dts                         1663 字节 mtime 6月 28 23:01
├── mt7622-rfb1-ubi.dts                                 951 字节 mtime 6月 28 23:01
├── mt7622-ruijie-rg-ew3200.dtsi                       3733 字节 mtime 6月 28 23:01
├── mt7622-ruijie-rg-ew3200gx-pro.dts                  1609 字节 mtime 6月 28 23:01
├── mt7622-smartrg-SDG-841-t6.dts                      9216 字节 mtime 6月 28 23:01
├── mt7622-totolink-a8000ru.dts                        6211 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr.dtsi                        3213 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v1.dts                      1678 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v1.dtsi                      798 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v1-ubootmod.dts             1632 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v2.dts                      1678 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v2.dtsi                      812 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v2-ubootmod.dts             1632 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v3.dts                      1678 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v3.dtsi                      831 字节 mtime 6月 28 23:01
├── mt7622-ubnt-unifi-6-lr-v3-ubootmod.dts             1632 字节 mtime 6月 28 23:01
├── mt7622-xiaomi-redmi-router-ax6s.dts                6235 字节 mtime 6月 28 23:01
├── mt7623a-unielec-u7623-02.dts                        633 字节 mtime 6月 28 23:01
├── mt7623a-unielec-u7623-02.dtsi                      5481 字节 mtime 6月 28 23:01
├── mt7623a-unielec-u7623-02-emmc-512m.dts              593 字节 mtime 6月 28 23:01
├── mt7629-iptime-a6004mx.dts                          5100 字节 mtime 6月 28 23:01
├── mt7629-linksys-ea7500-v3.dts                       4881 字节 mtime 6月 28 23:01
├── mt7629-netgear-ex6250-v2.dts                       3925 字节 mtime 6月 28 23:01
├── mt7629-tplink_eap225-v5.dts                        3352 字节 mtime 6月 28 23:01
├── mt7981a-comfast-cf-e393ax.dts                      4330 字节 mtime 6月 28 23:01
├── mt7981a-edgecore-eap111.dts                        3671 字节 mtime 6月 28 23:01
├── mt7981a-glinet-gl-x3000.dts                         196 字节 mtime 6月 28 23:01
├── mt7981a-glinet-gl-x3000-xe3000-common.dtsi         4708 字节 mtime 6月 28 23:01
├── mt7981a-glinet-gl-xe3000.dts                        387 字节 mtime 6月 28 23:01
├── mt7981a-ubnt-unifi-6-plus.dts                      2849 字节 mtime 6月 28 23:01
├── mt7981b-abt-asr3000.dts                            4580 字节 mtime 6月 28 23:01
├── mt7981b-asus-rt-ax52.dts                           5096 字节 mtime 6月 28 23:01
├── mt7981b-cetron-ct3003.dts                          4185 字节 mtime 6月 28 23:01
├── mt7981b-cmcc-a10.dtsi                              4265 字节 mtime 6月 28 23:01
├── mt7981b-cmcc-a10-stock.dts                          663 字节 mtime 6月 28 23:01
├── mt7981b-cmcc-a10-ubootmod.dts                       481 字节 mtime 6月 28 23:01
├── mt7981b-cmcc-rax3000m.dts                          2468 字节 mtime 6月 28 23:01
├── mt7981b-cmcc-rax3000m-emmc.dtso                    2030 字节 mtime 6月 28 23:01
├── mt7981b-cmcc-rax3000m-nand.dtso                    2682 字节 mtime 6月 28 23:01
├── mt7981b-confiabits-mt7981.dts                      5104 字节 mtime 6月 28 23:01
├── mt7981b-cudy-ap3000outdoor-v1.dts                  3802 字节 mtime 6月 28 23:01
├── mt7981b-cudy-ap3000-v1.dts                         3970 字节 mtime 6月 28 23:01
├── mt7981b-cudy-m3000-v1.dts                          3821 字节 mtime 6月 28 23:01
├── mt7981b-cudy-re3000-v1.dts                         3781 字节 mtime 6月 28 23:01
├── mt7981b-cudy-tr3000-v1.dts                         4161 字节 mtime 6月 28 23:01
├── mt7981b-cudy-wr3000s-v1.dts                        4904 字节 mtime 6月 28 23:01
├── mt7981b-cudy-wr3000-v1.dts                         4400 字节 mtime 6月 28 23:01
├── mt7981b-dlink-aquila-pro-ai-m30-a1.dts             5091 字节 mtime 6月 28 23:01
├── mt7981b-gatonetworks-gdsp.dts                      6337 字节 mtime 6月 28 23:01
├── mt7981b-glinet-gl-mt2500.dts                       3445 字节 mtime 6月 28 23:01
├── mt7981b-glinet-gl-mt3000.dts                       4254 字节 mtime 6月 28 23:01
├── mt7981b-h3c-magic-nx30-pro.dts                     4100 字节 mtime 6月 28 23:01
├── mt7981b-huasifei-wh3000.dts                        3312 字节 mtime 6月 28 23:01
├── mt7981b-jcg-q30-pro.dts                            3875 字节 mtime 6月 28 23:01
├── mt7981b-keenetic-kn-3811.dts                       6423 字节 mtime 6月 28 23:01
├── mt7981b-keenetic-kn-3911.dts                       5408 字节 mtime 6月 28 23:01
├── mt7981b-mercusys-mr80x-v3.dts                      3930 字节 mtime 6月 28 23:01
├── mt7981b-netis-nx31.dts                             5277 字节 mtime 6月 28 23:01
├── mt7981b-nokia-ea0326gmp.dts                        4810 字节 mtime 6月 28 23:01
├── mt7981b-openembed-som7981.dts                      5000 字节 mtime 6月 28 23:01
├── mt7981b-openwrt-one.dts                            8073 字节 mtime 6月 28 23:01
├── mt7981b-qihoo-360t7.dts                            3859 字节 mtime 6月 28 23:01
├── mt7981b-routerich-ax3000-common.dtsi               5254 字节 mtime 6月 28 23:01
├── mt7981b-routerich-ax3000.dts                       3716 字节 mtime 6月 28 23:01
├── mt7981b-routerich-ax3000-ubootmod.dts               874 字节 mtime 6月 28 23:01
├── mt7981b-routerich-ax3000-v1.dts                    5927 字节 mtime 6月 28 23:01
├── mt7981b-unielec-u7981-01.dtsi                      1863 字节 mtime 6月 28 23:01
├── mt7981b-unielec-u7981-01-emmc.dts                  1789 字节 mtime 6月 28 23:01
├── mt7981b-unielec-u7981-01-nand.dts                  2222 字节 mtime 6月 28 23:01
├── mt7981b-wavlink-wl-wn573hx3.dts                    3092 字节 mtime 6月 28 23:01
├── mt7981b-wavlink-wl-wn586x3.dts                     4542 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-ax3000t.dts                694 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-ax3000t.dtsi               434 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-ax3000t-ubootmod.dts       552 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-common.dtsi               7577 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-wr30u.dtsi                 456 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-wr30u-stock.dts            664 字节 mtime 6月 28 23:01
├── mt7981b-xiaomi-mi-router-wr30u-ubootmod.dts         534 字节 mtime 6月 28 23:01
├── mt7981b-yuncore-ax835.dts                          4219 字节 mtime 6月 28 23:01
├── mt7981b-zbtlink-zbt-z8102ax.dts                    5421 字节 mtime 6月 28 23:01
├── mt7981b-zbtlink-zbt-z8103ax.dts                    4684 字节 mtime 6月 28 23:01
├── mt7981b-zyxel-nwa50ax-pro.dts                      3875 字节 mtime 6月 28 23:01
├── mt7986a-acelink-ew-7886cax.dts                     4570 字节 mtime 6月 28 23:01
├── mt7986a-acer-predator-w6d.dts                      3778 字节 mtime 6月 28 23:01
├── mt7986a-acer-predator-w6.dts                       3994 字节 mtime 6月 28 23:01
├── mt7986a-acer-vero-w6m.dts                          1089 字节 mtime 6月 28 23:01
├── mt7986a-acer-w6-common.dtsi                        7811 字节 mtime 6月 28 23:01
├── mt7986a-asus-rt-ax59u.dts                          5639 字节 mtime 6月 28 23:01
├── mt7986a-asus-tuf-ax4200.dts                        7857 字节 mtime 6月 28 23:01
├── mt7986a-asus-tuf-ax6000.dts                        8308 字节 mtime 6月 28 23:01
├── mt7986a-bananapi-bpi-r3-mini.dts                  22634 字节 mtime 6月 28 23:01
├── mt7986a-dlink-aquila-pro-ai-m60-a1.dts             6429 字节 mtime 6月 28 23:01
├── mt7986a-glinet-gl-mt6000.dts                       6890 字节 mtime 6月 28 23:01
├── mt7986a-jdcloud-re-cp-03.dts                       6388 字节 mtime 6月 28 23:01
├── mt7986a-netcore-n60.dts                            5014 字节 mtime 6月 28 23:01
├── mt7986a-ruijie-rg-x60-pro.dts                      4878 字节 mtime 6月 28 23:01
├── mt7986a-smartrg-bonanza-peak.dtsi                 10222 字节 mtime 6月 28 23:01
├── mt7986a-smartrg-SDG-8612.dts                       1090 字节 mtime 6月 28 23:01
├── mt7986a-smartrg-SDG-8614.dts                       2208 字节 mtime 6月 28 23:01
├── mt7986a-smartrg-SDG-8622.dts                        557 字节 mtime 6月 28 23:01
├── mt7986a-smartrg-SDG-8632.dts                        557 字节 mtime 6月 28 23:01
├── mt7986a-tplink-tl-xdr4288.dts                      1306 字节 mtime 6月 28 23:01
├── mt7986a-tplink-tl-xdr6086.dts                      1169 字节 mtime 6月 28 23:01
├── mt7986a-tplink-tl-xdr6088.dts                      1319 字节 mtime 6月 28 23:01
├── mt7986a-tplink-tl-xdr-common.dtsi                  5096 字节 mtime 6月 28 23:01
├── mt7986a-tplink-tl-xtr8488.dts                      6895 字节 mtime 6月 28 23:01
├── mt7986a-xiaomi-redmi-router-ax6000.dtsi            4804 字节 mtime 6月 28 23:01
├── mt7986a-xiaomi-redmi-router-ax6000-stock.dts        694 字节 mtime 6月 28 23:01
├── mt7986a-xiaomi-redmi-router-ax6000-ubootmod.dts     537 字节 mtime 6月 28 23:01
├── mt7986a-zyxel-ex5601-t0-common.dtsi                8447 字节 mtime 6月 28 23:01
├── mt7986a-zyxel-ex5601-t0-stock.dts                  2104 字节 mtime 6月 28 23:01
├── mt7986a-zyxel-ex5601-t0-ubootmod.dts               2040 字节 mtime 6月 28 23:01
├── mt7986a-zyxel-ex5700-telenor.dts                   6532 字节 mtime 6月 28 23:01
├── mt7986b-mercusys-mr90x-v1-common.dtsi              4363 字节 mtime 6月 28 23:01
├── mt7986b-mercusys-mr90x-v1.dts                       701 字节 mtime 6月 28 23:01
├── mt7986b-mercusys-mr90x-v1-ubi.dts                  2003 字节 mtime 6月 28 23:01
├── mt7986b-netgear-wax220.dts                         5560 字节 mtime 6月 28 23:01
├── mt7986b-tplink-re6000xd.dts                        5489 字节 mtime 6月 28 23:01
├── mt7987a-hiveton-h5000m.dts                         1742 字节 mtime 6月 28 23:01
├── mt7988a-arcadyan-mozart.dts                        5800 字节 mtime 6月 28 23:01
├── mt7988a-smartrg-mt-stuart.dtsi                    12560 字节 mtime 6月 28 23:01
├── mt7988a-smartrg-SDG-8733.dts                        333 字节 mtime 6月 28 23:01
├── mt7988a-smartrg-SDG-8734.dts                       1301 字节 mtime 6月 28 23:01
├── mt7988a-tplink-tl-7dr7299-v1.dts                  10221 字节 mtime 6月 28 23:01
├── mt7988d-smartrg-SDG-8733A.dts                      2421 字节 mtime 6月 28 23:01
├── mt7988d-tplink-tl-7dr7230-rev1.0-sp2.dts           8188 字节 mtime 6月 28 23:01
├── mt7988d-tplink-tl-7dr7230-v1.dts                    909 字节 mtime 7月 1 12:06
├── mt7988d-tplink-tl-7dr7230-v2.dts                    690 字节 mtime 7月 1 12:06 【本设备 DTS】
├── mt7988d-tplink-tl-7dr7250-v1.dts                   1062 字节 mtime 7月 1 12:06
└── mt7988d-tplink-tl-7dr-common.dtsi                  6276 字节 mtime 7月 3 23:17
```

### 4.4 files 子树

当次证据：`ls -l target/linux/mediatek/files` 及逐层下钻输出（2026-08-23）。已到叶子。

```
target/linux/mediatek/files/
└── drivers/
    ├── leds/
    │   └── leds-smartrg-system.c              5262 字节 mtime 6月 28 23:01
    └── net/
        └── phy/
            ├── en8801sc.c                    30025 字节 mtime 6月 28 23:01
            ├── en8801sc.h                     6994 字节 mtime 6月 28 23:01
            └── rtk/
                ├── Makefile                    2908 字节 mtime 6月 28 23:01
                ├── modules.builtin               43 字节 mtime 6月 28 23:01
                ├── rtl8367s.c                 13267 字节 mtime 6月 28 23:01
                ├── rtl8367s_dbg.c             17887 字节 mtime 6月 28 23:01
                ├── rtl8367s_mdio.c             6881 字节 mtime 6月 28 23:01
                └── rtl8367c/                  （58 个 .c ＋ include/ 62 个 .h）
                    ├── acl.c                  71684 字节 mtime 6月 28 23:01
                    ├── cpu.c                  13859 字节 mtime 6月 28 23:01
                    ├── dot1x.c                24062 字节 mtime 6月 28 23:01
                    ├── eee.c                   4278 字节 mtime 6月 28 23:01
                    ├── i2c.c                  11186 字节 mtime 6月 28 23:01
                    ├── igmp.c                 40873 字节 mtime 6月 28 23:01
                    ├── interrupt.c            12798 字节 mtime 6月 28 23:01
                    ├── l2.c                   86636 字节 mtime 6月 28 23:01
                    ├── leaky.c                16543 字节 mtime 6月 28 23:01
                    ├── led.c                  21024 字节 mtime 6月 28 23:01
                    ├── mirror.c               15897 字节 mtime 6月 28 23:01
                    ├── oam.c                   5470 字节 mtime 6月 28 23:01
                    ├── port.c                 75011 字节 mtime 6月 28 23:01
                    ├── ptp.c                  19809 字节 mtime 6月 28 23:01
                    ├── qos.c                  41803 字节 mtime 6月 28 23:01
                    ├── rate.c                 17990 字节 mtime 6月 28 23:01
                    ├── rldp.c                 11366 字节 mtime 6月 28 23:01
                    ├── rtk_hal.c              22708 字节 mtime 6月 28 23:01
                    ├── rtk_switch.c           52874 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_acl.c     37330 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv.c         15336 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_cputag.c  10361 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_dot1x.c   11513 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_eav.c     27617 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_eee.c      3950 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_fc.c      42141 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_green.c   13227 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_hsb.c      2769 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_i2c.c     11462 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_igmp.c    55683 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_inbwctrl.c  5439 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_interrupt.c  6795 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_led.c     23405 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_lut.c     46263 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_meter.c    9234 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_mib.c     15876 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_mirror.c  13535 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_misc.c     6672 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_oam.c      5467 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_phy.c     11505 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_port.c   217041 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_portIsolation.c  3576 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_qos.c     23213 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_rldp.c    17708 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_rma.c     11309 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_scheduling.c  14393 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_storm.c   24689 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_svlan.c   29231 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_trunking.c  10879 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_unknownMulticast.c   7082 字节 mtime 6月 28 23:01
                    ├── rtl8367c_asicdrv_vlan.c    47165 字节 mtime 6月 28 23:01
                    ├── smi.c                  11924 字节 mtime 6月 28 23:01
                    ├── stat.c                 19294 字节 mtime 6月 28 23:01
                    ├── storm.c                23964 字节 mtime 6月 28 23:01
                    ├── svlan.c                70790 字节 mtime 6月 28 23:01
                    ├── trap.c                 35509 字节 mtime 6月 28 23:01
                    ├── trunk.c                16973 字节 mtime 6月 28 23:01
                    ├── vlan.c                 61613 字节 mtime 6月 28 23:01
                    └── include/               （62 个 .h）
                        ├── acl.h                          28730 字节 mtime 6月 28 23:01
                        ├── cpu.h                           9220 字节 mtime 6月 28 23:01
                        ├── dot1x.h                        15577 字节 mtime 6月 28 23:01
                        ├── eee.h                           2283 字节 mtime 6月 28 23:01
                        ├── i2c.h                           4321 字节 mtime 6月 28 23:01
                        ├── igmp.h                         21387 字节 mtime 6月 28 23:01
                        ├── interrupt.h                     7654 字节 mtime 6月 28 23:01
                        ├── l2.h                           38352 字节 mtime 6月 28 23:01
                        ├── leaky.h                        10799 字节 mtime 6月 28 23:01
                        ├── led.h                          13788 字节 mtime 6月 28 23:01
                        ├── mirror.h                        8577 字节 mtime 6月 28 23:01
                        ├── oam.h                           4125 字节 mtime 6月 28 23:01
                        ├── port.h                         30803 字节 mtime 6月 28 23:01
                        ├── ptp.h                          14676 字节 mtime 6月 28 23:01
                        ├── qos.h                          26039 字节 mtime 6月 28 23:01
                        ├── rate.h                         10589 字节 mtime 6月 28 23:01
                        ├── rldp.h                          6025 字节 mtime 6月 28 23:01
                        ├── rtk_error.h                    23303 字节 mtime 6月 28 23:01
                        ├── rtk_hal.h                       2303 字节 mtime 6月 28 23:01
                        ├── rtk_switch.h                   21989 字节 mtime 6月 28 23:01
                        ├── rtk_types.h                     3746 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_acl.h          6805 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_cputag.h       1946 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_dot1x.h        2132 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_eav.h          3849 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_eee.h           998 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_fc.h           5995 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_green.h        1547 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv.h              4077 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_hsb.h          1285 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_i2c.h          1427 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_igmp.h         7197 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_inbwctrl.h     1146 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_interrupt.h    1954 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_led.h          4028 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_lut.h          5683 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_meter.h        1389 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_mib.h          4026 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_mirror.h       2562 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_misc.h         1364 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_oam.h          1428 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_phy.h          1628 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_port.h         7469 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_portIsolation.h  1103 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_qos.h          3820 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_rldp.h         2839 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_rma.h          1684 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_scheduling.h   2770 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_storm.h        3739 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_svlan.h        4730 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_trunking.h     2051 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_unknownMulticast.h  1999 字节 mtime 6月 28 23:01
                        ├── rtl8367c_asicdrv_vlan.h         6037 字节 mtime 6月 28 23:01
                        ├── rtl8367c_base.h                40189 字节 mtime 6月 28 23:01
                        ├── rtl8367c_reg.h               1066571 字节 mtime 6月 28 23:01 【本树最大单文件】
                        ├── smi.h                           1614 字节 mtime 6月 28 23:01
                        ├── stat.h                         12665 字节 mtime 6月 28 23:01
                        ├── storm.h                        12313 字节 mtime 6月 28 23:01
                        ├── svlan.h                        30630 字节 mtime 6月 28 23:01
                        ├── trap.h                         23420 字节 mtime 6月 28 23:01
                        ├── trunk.h                        10369 字节 mtime 6月 28 23:01
                        └── vlan.h                         28368 字节 mtime 6月 28 23:01
```

计数（人工点数）：files 根层 drivers 1 目录；leds 下文件 1；net/phy 直属文件 2＋rtk 目录；rtk 直属文件 5＋rtl8367c 目录；rtl8367c 下 .c 文件 58＋include 目录；include 下 .h 文件 62。合计文件 128 个。

### 4.5 files-6.6 子树

当次证据：`ls -l target/linux/mediatek/files-6.6` 及逐层下钻输出（2026-08-23）。四个一级分支：arch／drivers／include／net，全部到叶子。

#### 4.5.1 arch/arm64/boot/dts/mediatek

一层到底；文件共 75 个（人工逐行点数）。此目录与 4.3 的 `dts/` 为两处设备树文件并存位置（本目录无 7dr 系列 7dr7230/7dr7250/7dr7299 设备文件）。

```
target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/
├── mt7981.dtsi                                        22360 字节 mtime 6月 28 23:01
├── mt7981-rfb.dts                                      3388 字节 mtime 6月 28 23:01
├── mt7981-rfb-mxl-2p5g-phy-eth1.dtso                    580 字节 mtime 6月 28 23:01
├── mt7981-rfb-mxl-2p5g-phy-swp5.dtso                    600 字节 mtime 6月 28 23:01
├── mt7981-rfb-spim-nand.dtso                           1401 字节 mtime 6月 28 23:01
├── mt7981-rfb-spim-nor.dtso                            1109 字节 mtime 6月 28 23:01
├── mt7986a-rfb.dtsi                                    7119 字节 mtime 6月 28 23:01
├── mt7986a-rfb-spim-nand.dts                            942 字节 mtime 6月 28 23:01
├── mt7986a-rfb-spim-nor.dts                             932 字节 mtime 6月 28 23:01
├── mt7987a-bananapi-bpi-r4-lite-1pcie-2L.dtso           481 字节 mtime 6月 28 23:01
├── mt7987a-bananapi-bpi-r4-lite-2pcie-1L.dtso           477 字节 mtime 6月 28 23:01
├── mt7987a-bananapi-bpi-r4-lite.dts                    4337 字节 mtime 6月 28 23:01
├── mt7987a-bananapi-bpi-r4-lite-mikrobus.dtsi          3040 字节 mtime 6月 28 23:01
├── mt7987a.dtsi                                        1040 字节 mtime 6月 28 23:01
├── mt7987a-rfb.dts                                     1788 字节 mtime 6月 28 23:01
├── mt7987b.dtsi                                         553 字节 mtime 6月 28 23:01
├── mt7987.dtsi                                        22740 字节 mtime 6月 28 23:01
├── mt7987-emmc.dtsi                                    1689 字节 mtime 6月 28 23:01
├── mt7987-emmc.dtso                                    1844 字节 mtime 6月 28 23:01
├── mt7987-netsys.dtsi                                  4779 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-an8801sb.dtso                     689 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-an8855.dtso                      4195 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-an8855-gsw.dtso                  1070 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-e2p5g.dtso                        677 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-mt7531.dtso                      1417 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-mt7531-gsw.dtso                  1573 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth0-rtl8221.dtso                     1200 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth1-i2p5g.dtso                        529 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth2-an8801sb.dtso                     716 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth2-e2p5g.dtso                        641 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth2-sfp.dtso                          886 字节 mtime 6月 28 23:01
├── mt7987-netsys-eth2-usb.dtso                          412 字节 mtime 6月 28 23:01
├── mt7987-pinctrl.dtsi                                 5218 字节 mtime 6月 28 23:01
├── mt7987-sd.dtso                                      1351 字节 mtime 6月 28 23:01
├── mt7987-spidev.dtso                                   514 字节 mtime 6月 28 23:01
├── mt7987-spim-nand.dtso                               2317 字节 mtime 6月 28 23:01
├── mt7987-spim-nor.dtso                                1202 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4.dts                          823 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4.dtsi                        6909 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4-emmc.dtso                   1197 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4-poe.dts                      484 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4-pro.dts                    14189 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4-rtc.dtso                     287 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4-sd.dtso                     1166 字节 mtime 6月 28 23:01
├── mt7988a-bananapi-bpi-r4-wifi-mt7996a.dtso           1793 字节 mtime 6月 28 23:01
├── mt7988a.dtsi                                       44075 字节 mtime 6月 28 23:01
├── mt7988a-rfb-2pcie.dtso                               858 字节 mtime 6月 28 23:01
├── mt7988a-rfb-4pcie.dtso                               948 字节 mtime 6月 28 23:01
├── mt7988a-rfb.dts                                     4006 字节 mtime 6月 28 23:01
├── mt7988a-rfb-emmc.dtso                               1665 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth0-gsw.dtso                           3800 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth1-an8831x.dtso                       1173 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth1-aqr.dtso                            851 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth1-cux3410.dtso                       1341 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth1-i2p5g-phy.dtso                      528 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth1-mxl.dtso                            696 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth1-sfp.dtso                            877 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth2-an8831x.dtso                       1292 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth2-aqr.dtso                            851 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth2-cux3410.dtso                       1304 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth2-mxl86252.dtso                      2167 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth2-mxl.dtso                            692 字节 mtime 6月 28 23:01
├── mt7988a-rfb-eth2-sfp.dtso                            879 字节 mtime 6月 28 23:01
├── mt7988a-rfb-mxl86252.dts                            4798 字节 mtime 6月 28 23:01
├── mt7988a-rfb-sd.dtso                                 1120 字节 mtime 6月 28 23:01
├── mt7988a-rfb-snfi-nand.dtso                          1210 字节 mtime 6月 28 23:01
├── mt7988a-rfb-spidev.dtso                              469 字节 mtime 6月 28 23:01
├── mt7988a-rfb-spim-nand.dtso                          1376 字节 mtime 6月 28 23:01
├── mt7988a-rfb-spim-nand-factory.dtso                  1333 字节 mtime 6月 28 23:01
├── mt7988a-rfb-spim-nand-nmbm.dtso                     2446 字节 mtime 6月 28 23:01
├── mt7988a-rfb-spim-nor.dtso                           1344 字节 mtime 6月 28 23:01
├── mt7988d-rfb-2pcie.dtso                               530 字节 mtime 6月 28 23:01
├── mt7988d-rfb.dts                                     1545 字节 mtime 6月 28 23:01
├── mt7988d-rfb-eth0-gsw.dtso                           3800 字节 mtime 6月 28 23:01
└── mt7988d-rfb-eth2-sfp.dtso                            878 字节 mtime 6月 28 23:01
```

#### 4.5.2 drivers

```
target/linux/mediatek/files-6.6/drivers/
├── clk/
│   └── mediatek/
│       ├── clk-mt7987-apmixed.c               4394 字节 mtime 6月 28 23:01
│       ├── clk-mt7987-eth.c                   2915 字节 mtime 6月 28 23:01
│       ├── clk-mt7987-infracfg.c             12199 字节 mtime 6月 28 23:01
│       ├── clk-mt7987-mcusys.c                1384 字节 mtime 6月 28 23:01
│       └── clk-mt7987-topckgen.c             13050 字节 mtime 6月 28 23:01
├── mfd/
│   └── airoha-an8855.c                        7676 字节 mtime 6月 28 23:01
├── net/
│   ├── dsa/
│   │   ├── an8855.c                          65718 字节 mtime 6月 28 23:01
│   │   ├── an8855.h                          29963 字节 mtime 6月 28 23:01
│   │   ├── an8855_nl.c                        6697 字节 mtime 6月 28 23:01
│   │   ├── an8855_nl.h                         844 字节 mtime 6月 28 23:01
│   │   └── mxl862xx/
│   │       ├── Kconfig                          212 字节 mtime 6月 28 23:01
│   │       ├── Makefile                         127 字节 mtime 6月 28 23:01
│   │       ├── mxl862xx-api.h                 56126 字节 mtime 6月 28 23:01
│   │       ├── mxl862xx.c                    123621 字节 mtime 6月 28 23:01
│   │       ├── mxl862xx-cmd.h                 11312 字节 mtime 6月 28 23:01
│   │       ├── mxl862xx.h                      2391 字节 mtime 6月 28 23:01
│   │       ├── mxl862xx-host.c                 4289 字节 mtime 6月 28 23:01
│   │       └── mxl862xx-host.h                  171 字节 mtime 6月 28 23:01
│   ├── ethernet/
│   │   └── mediatek/
│   │       ├── mtk_eth_dbg.c                 74748 字节 mtime 6月 28 23:01
│   │       ├── mtk_eth_dbg.h                 13731 字节 mtime 6月 28 23:01
│   │       ├── mtk_eth_reset.c                2199 字节 mtime 6月 28 23:01
│   │       ├── mtk_eth_reset.h                1037 字节 mtime 6月 28 23:01
│   │       └── mtk_hnat/                     （目录条目 mtime 8月 5 00:59）
│   │           ├── hnat.c                    30000 字节 mtime 6月 28 23:01
│   │           ├── hnat_debugfs.c            96521 字节 mtime 6月 28 23:01
│   │           ├── hnat.h                    37183 字节 mtime 6月 28 23:01
│   │           ├── hnat_mcast.c               9192 字节 mtime 7月 1 15:16
│   │           ├── hnat_mcast.h               1726 字节 mtime 6月 28 23:01
│   │           ├── hnat_nf_hook.c            97236 字节 mtime 8月 5 00:59
│   │           ├── hnat_stag.c                1584 字节 mtime 6月 28 23:01
│   │           ├── Makefile                    227 字节 mtime 6月 28 23:01
│   │           └── nf_hnat_mtk.h              6468 字节 mtime 6月 28 23:01
│   ├── mdio/
│   │   └── mdio-an8855.c                      2786 字节 mtime 6月 28 23:01
│   ├── phy/
│   │   ├── air_an8855.c                       7803 字节 mtime 6月 28 23:01
│   │   ├── air_en8811h_api.c                 46003 字节 mtime 6月 28 23:01
│   │   ├── air_en8811h_api.h                  3142 字节 mtime 6月 28 23:01
│   │   ├── air_en8811h_fw.h                 921859 字节 mtime 6月 28 23:01 【大文件：PHY 固件头】
│   │   ├── air_en8811h.h                      4203 字节 mtime 6月 28 23:01
│   │   ├── air_en8811h_main.c                12573 字节 mtime 6月 28 23:01
│   │   ├── airoha/
│   │   │   └── an8855/
│   │   │       ├── an8855.c                  37889 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_common.c            1985 字节 mtime 6月 28 23:01
│   │   │       ├── an8855.h                   3889 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_mdio.c             12692 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_nl.c                8206 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_nl.h                 824 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_regs.h              5062 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_swconfig.c         12865 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_swconfig.h           587 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_vlan.c              4614 字节 mtime 6月 28 23:01
│   │   │       ├── an8855_vlan.h               879 字节 mtime 6月 28 23:01
│   │   │       ├── Kconfig                     293 字节 mtime 6月 28 23:01
│   │   │       └── Makefile                    221 字节 mtime 6月 28 23:01
│   │   ├── an8801.c                          46302 字节 mtime 6月 28 23:01
│   │   ├── an8801.h                           5966 字节 mtime 6月 28 23:01
│   │   ├── mtk/
│   │   │   └── mt753x/
│   │   │       ├── Kconfig                      69 字节 mtime 6月 28 23:01
│   │   │       ├── Makefile                    269 字节 mtime 6月 28 23:01
│   │   │       ├── mt7530.c                  16686 字节 mtime 6月 28 23:01
│   │   │       ├── mt7530.h                    211 字节 mtime 6月 28 23:01
│   │   │       ├── mt7531.c                  32970 字节 mtime 6月 28 23:01
│   │   │       ├── mt7531.h                    246 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_common.c            1896 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_extphy.c            1433 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_extphy.h             387 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x.h                   7190 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_mdio.c             19394 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_nl.c                8201 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_nl.h                 826 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_phy.c              50838 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_phy.h               4254 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_regs.h              8858 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_swconfig.c         12448 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_swconfig.h           597 字节 mtime 6月 28 23:01
│   │   │       ├── mt753x_vlan.c              4462 字节 mtime 6月 28 23:01
│   │   │       └── mt753x_vlan.h               881 字节 mtime 6月 28 23:01
│   │   └── rtl8261n/
│   │       ├── error.h                       10398 字节 mtime 6月 28 23:01
│   │       ├── Kconfig                         122 字节 mtime 6月 28 23:01
│   │       ├── Makefile                        278 字节 mtime 6月 28 23:01
│   │       ├── phy_patch.c                    5334 字节 mtime 6月 28 23:01
│   │       ├── phy_patch.h                    7208 字节 mtime 6月 28 23:01
│   │       ├── phy_rtl826xb_patch.c          46013 字节 mtime 6月 28 23:01
│   │       ├── phy_rtl826xb_patch.h           1620 字节 mtime 6月 28 23:01
│   │       ├── rtk_osal.c                     1289 字节 mtime 6月 28 23:01
│   │       ├── rtk_osal.h                     3234 字节 mtime 6月 28 23:01
│   │       ├── rtk_phy.c                      8415 字节 mtime 6月 28 23:01
│   │       ├── rtk_phylib.c                   2305 字节 mtime 6月 28 23:01
│   │       ├── rtk_phylib_def.h               4982 字节 mtime 6月 28 23:01
│   │       ├── rtk_phylib.h                   2956 字节 mtime 6月 28 23:01
│   │       ├── rtk_phylib_rtl826xb.c          1577 字节 mtime 6月 28 23:01
│   │       ├── rtk_phylib_rtl826xb.h           549 字节 mtime 6月 28 23:01
│   │       ├── type.h                         1793 字节 mtime 6月 28 23:01
│   │       └── construct/
│   │           ├── conf_rtl8261n_c.c         157202 字节 mtime 6月 28 23:01
│   │           └── conf_rtl8264b.c           235198 字节 mtime 6月 28 23:01
│   ├── usb/
│   │   ├── cdc_mbim.c                        20105 字节 mtime 6月 28 23:01
│   │   ├── cdc_ncm.c                         63059 字节 mtime 6月 28 23:01
│   │   ├── qmi_wwan.c                        57959 字节 mtime 6月 28 23:01
│   │   └── rndis_host.c                      22472 字节 mtime 6月 28 23:01
│   └── wireless/
│       └── wifi_utility/
│           ├── Makefile                         70 字节 mtime 6月 28 23:01
│           ├── mt_wifi_mtd.c                  1858 字节 mtime 6月 28 23:01
│           └── pci_mediatek_rbus.c            9764 字节 mtime 6月 28 23:01
├── nvmem/
│   └── an8855-efuse.c                         1674 字节 mtime 6月 28 23:01
├── pinctrl/
│   └── mediatek/
│       ├── pinctrl-mt7987.c                  33252 字节 mtime 6月 28 23:01
│       └── pinctrl-mt7988.c                  58564 字节 mtime 6月 28 23:01
└── usb/
    └── host/
        ├── unusual-declaration.h              1013 字节 mtime 6月 28 23:01
        ├── unusual-statement.h                 539 字节 mtime 6月 28 23:01
        ├── xhci-mtk-chgdt-en.c                3984 字节 mtime 6月 28 23:01
        ├── xhci-mtk-discth.c                  4056 字节 mtime 6月 28 23:01
        ├── xhci-mtk-hstx-srctrl.c             4096 字节 mtime 6月 28 23:01
        ├── xhci-mtk-intr-en.c                 4037 字节 mtime 6月 28 23:01
        ├── xhci-mtk-preemphasic.c             4711 字节 mtime 6月 28 23:01
        ├── xhci-mtk-reg.c                    11710 字节 mtime 6月 28 23:01
        ├── xhci-mtk-term-vref.c               4111 字节 mtime 6月 28 23:01
        ├── xhci-mtk-test.c                   28263 字节 mtime 6月 28 23:01
        ├── xhci-mtk-test.h                     693 字节 mtime 6月 28 23:01
        ├── xhci-mtk-unusual.c                 6586 字节 mtime 6月 28 23:01
        ├── xhci-mtk-unusual.h                 6482 字节 mtime 6月 28 23:01
        └── xhci-mtk-vrt-vref.c                4101 字节 mtime 6月 28 23:01
```

计数核对（人工点数）：clk/mediatek 5；mfd 1；net/dsa 直属 4＋mxl862xx 8；ethernet/mediatek 直属 4＋mtk_hnat 9；mdio 1；phy 直属 8＋airoha/an8855 13＋mtk/mt753x 20＋rtl8261n 直属 16＋construct 2；net/usb 4；wireless/wifi_utility 3；nvmem 1；pinctrl/mediatek 2；usb/host 14。drivers 合计文件 115 个。

#### 4.5.3 include

```
target/linux/mediatek/files-6.6/include/
├── dt-bindings/
│   ├── clock/
│   │   └── mediatek,mt7987-clk.h              6254 字节 mtime 6月 28 23:01
│   └── reset/
│       └── mediatek,mt7987-resets.h            316 字节 mtime 6月 28 23:01
├── linux/
│   └── mfd/
│       └── airoha-an8855-mfd.h                1192 字节 mtime 6月 28 23:01
├── net/
│   └── ra_nat.h                              20442 字节 mtime 6月 28 23:01
└── uapi/
    └── linux/
        ├── mtk_nl80211_inc/
        │   └── mtk_vendor_nl80211.h         133514 字节 mtime 6月 28 23:01
        └── wapp/
            ├── mt_wlan_cmm_oid.h             3074 字节 mtime 6月 28 23:01
            └── wapp_cmm_type.h             34778 字节 mtime 6月 28 23:01
```

计数：文件 8 个。已到叶子。

#### 4.5.4 net

```
target/linux/mediatek/files-6.6/net/
└── dsa/
    ├── tag_mxl862xx_8021q.c                   2926 字节 mtime 6月 28 23:01
    └── tag_mxl862xx.c                         4393 字节 mtime 6月 28 23:01
```

计数：文件 2 个。已到叶子。

files-6.6 子树合计（人工汇总）：4.5.1 arch 75＋4.5.2 drivers 115＋4.5.3 include 8＋4.5.4 net 2＝200 个文件。

### 4.6 filogic 子树

当次证据：`ls -l target/linux/mediatek/filogic` 及逐层下钻输出（2026-08-23）。已到叶子。

```
target/linux/mediatek/filogic/
├── base-files/
│   ├── etc/
│   │   ├── board.d/
│   │   │   ├── 01_leds                      6146 字节 mtime 7月 1 12:12
│   │   │   ├── 02_network                   8993 字节 mtime 7月 1 12:06
│   │   │   ├── 03_gpio_switches              427 字节 mtime 6月 28 23:01
│   │   │   ├── 04_defaults                   213 字节 mtime 6月 28 23:01
│   │   │   └── 05_compat-version             248 字节 mtime 6月 28 23:01
│   │   ├── config/
│   │   │   └── fstab                         190 字节 mtime 6月 28 23:01
│   │   ├── hotplug.d/
│   │   │   ├── firmware/
│   │   │   │   └── 11-mt76-caldata           558 字节 mtime 6月 28 23:01
│   │   │   ├── ieee80211/
│   │   │   │   ├── 05-wifi-migrate          1202 字节 mtime 6月 28 23:01
│   │   │   │   └── 11_fix_wifi_mac          7283 字节 mtime 6月 28 23:01
│   │   │   ├── iface/
│   │   │   │   └── 30-ext-devices-rps-setting    694 字节 mtime 6月 28 23:01
│   │   │   └── usb/
│   │   │       └── 30-ext-devices-rps-setting    694 字节 mtime 6月 28 23:01
│   │   ├── init.d/
│   │   │   └── bootcount                     735 字节 mtime 6月 28 23:01
│   │   └── uci-defaults/
│   │       └── 05_fix-compat-version         147 字节 mtime 6月 28 23:01
│   └── lib/
│       ├── preinit/
│       │   ├── 04_set_netdev_label           328 字节 mtime 6月 28 23:01
│       │   ├── 09_mount_cfg_part             538 字节 mtime 6月 28 23:01
│       │   ├── 10_fix_eth_mac.sh            1120 字节 mtime 6月 28 23:01
│       │   └── 75_rootfs_prepare             835 字节 mtime 6月 28 23:01
│       └── upgrade/
│           ├── mtk_mmc.sh                   3127 字节 mtime 6月 28 23:01
│           ├── mtk_nand.sh                  6565 字节 mtime 6月 28 23:01
│           └── platform.sh                  5600 字节 mtime 7月 1 12:06
├── config-6.6                              14319 字节 mtime 6月 28 23:01
└── target.mk                                 411 字节 mtime 6月 28 23:01
```

计数核对：根层直属文件 2（config-6.6、target.mk）；base-files 下 board.d 5＋config 1＋hotplug.d 各目录 1＋2＋1＋1＝5＋init.d 1＋uci-defaults 1＋preinit 4＋upgrade 3＝20。合计文件 22 个。

多副本现象就地标注：本子树与 4.7 的 filogic_a73/base-files 结构同名平行。

### 4.7 filogic_a73 子树

当次证据：`ls -l target/linux/mediatek/filogic_a73` 及逐层下钻输出（2026-08-23）。已到叶子。

```
target/linux/mediatek/filogic_a73/
├── base-files/
│   ├── etc/
│   │   ├── board.d/
│   │   │   ├── 01_leds                      3334 字节 mtime 7月 1 12:12
│   │   │   ├── 02_network                   6389 字节 mtime 7月 3 23:16
│   │   │   ├── 03_gpio_switches              133 字节 mtime 6月 28 23:01
│   │   │   ├── 04_defaults                   131 字节 mtime 6月 28 23:01
│   │   │   └── 05_compat-version             142 字节 mtime 6月 28 23:01
│   │   ├── config/
│   │   │   └── fstab                         190 字节 mtime 6月 28 23:01
│   │   ├── hotplug.d/
│   │   │   ├── firmware/
│   │   │   │   ├── 10-mt7992-e2p           1930 字节 mtime 7月 2 22:38
│   │   │   │   └── 11-mt76-caldata          143 字节 mtime 6月 28 23:01
│   │   │   ├── ieee80211/
│   │   │   │   ├── 05-wifi-migrate          1202 字节 mtime 6月 28 23:01
│   │   │   │   └── 11_fix_wifi_mac           604 字节 mtime 6月 28 23:01
│   │   │   ├── iface/
│   │   │   │   ├── 30-ext-devices-rps-setting    693 字节 mtime 6月 28 23:01
│   │   │   │   └── 80-fix-netmask           1096 字节 mtime 7月 1 12:06
│   │   │   └── usb/
│   │   │       └── 30-ext-devices-rps-setting    693 字节 mtime 6月 28 23:01
│   │   ├── init.d/
│   │   │   └── bootcount                     158 字节 mtime 6月 28 23:01
│   │   └── uci-defaults/
│   │       ├── 05_fix-compat-version          67 字节 mtime 6月 28 23:01
│   │       └── 99-restore-check             2133 字节 mtime 7月 1 12:06
│   └── lib/
│       ├── preinit/
│       │   ├── 04_set_netdev_label           746 字节 mtime 7月 1 12:12
│       │   ├── 09_mount_cfg_part             446 字节 mtime 6月 28 23:01
│       │   ├── 10_fix_eth_mac.sh            148 字节 mtime 6月 28 23:01
│       │   ├── 75_rootfs_prepare             688 字节 mtime 6月 28 23:01
│       │   └── 85_wifi_e2p                  3446 字节 mtime 7月 2 22:38
│       └── upgrade/
│           ├── keep.d/
│           │   └── tl-7dr7230-persist        127 字节 mtime 7月 1 12:06 【文件名含本设备名 TL-7DR7230】
│           ├── mtk_mmc.sh                   3127 字节 mtime 7月 3 20:44
│           ├── mtk_nand.sh                  6565 字节 mtime 7月 3 20:44
│           └── platform.sh                 1969 字节 mtime 7月 1 12:12
├── config-6.6                              14491 字节 mtime 8月 4 05:16
└── target.mk                                 655 字节 mtime 7月 1 12:12
```

计数核对：根层直属文件 2（config-6.6、target.mk）；base-files 下 board.d 5＋config 1＋hotplug.d 各目录 2＋2＋2＋1＝7＋init.d 1＋uci-defaults 2＋preinit 5＋upgrade（keep.d 1＋直属 3）＝4。base-files 合计 26，子树合计文件 28 个。

多副本现象就地标注：本子树与 4.6 的 filogic/base-files 结构同名平行（同名文件字节数互有差异）；`keep.d/tl-7dr7230-persist` 为本子树独有文件。

### 4.8 image 目录

当次证据：`ls -l target/linux/mediatek/image`（2026-08-23）。一层到底，无子目录；文件共 8 个（人工点数）。

```
target/linux/mediatek/image/
├── Config.in                1865 字节 mtime 6月 28 23:01
├── filogic_a73.mk          12787 字节 mtime 8月 5 00:59
├── filogic.mk              66479 字节 mtime 6月 28 23:01
├── gen_scatterfile.sh       2127 字节 mtime 6月 28 23:01（可执行）
├── Makefile                 4599 字节 mtime 6月 28 23:01
├── mt7622.mk               16670 字节 mtime 6月 28 23:01
├── mt7623.mk                7458 字节 mtime 6月 28 23:01
└── mt7629.mk                2404 字节 mtime 6月 28 23:01
```

### 4.9 patches-6.6 目录

当次证据：`ls -l target/linux/mediatek/patches-6.6`（2026-08-23）。一层到底，无子目录；文件总数 325（人工逐行点数与 `ls -1 … | wc -l` 辅助计数交叉一致）。按编号前缀顺序全列如下（本小节分两次写入，此为第一半）。

```
target/linux/mediatek/patches-6.6/
├── 0101-add-mtk-wifi-utility-rbus.patch                  1542 字节 mtime 6月 28 23:01
├── 100-dts-update-mt7622-rfb1.patch                      2047 字节 mtime 6月 28 23:01
├── 101-dts-update-mt7629-rfb.patch                       1149 字节 mtime 6月 28 23:01
├── 103-mt7623-enable-arch-timer.patch                     621 字节 mtime 6月 28 23:01
├── 104-mt7622-add-snor-irq.patch                          374 字节 mtime 6月 28 23:01
├── 105-dts-mt7622-enable-pstore.patch                     448 字节 mtime 6月 28 23:01
├── 106-dts-mt7622-disable_btif.patch                      524 字节 mtime 6月 28 23:01
├── 107-mt7622_fix_dts_mt7531_reg.patch                    688 字节 mtime 6月 28 23:01
├── 110-dts-fix-bpi2-console.patch                         264 字节 mtime 6月 28 23:01
├── 111-dts-fix-bpi64-console.patch                        363 字节 mtime 6月 28 23:01
├── 112-dts-fix-bpi64-lan-names.patch                      598 字节 mtime 6月 28 23:01
├── 113-dts-fix-bpi64-leds-and-buttons.patch              1135 字节 mtime 6月 28 23:01
├── 114-dts-bpi64-disable-rtc.patch                        245 字节 mtime 6月 28 23:01
├── 115-Revert-arm64-dts-mediatek-fix-t-phy-unit-name.patch      1010 字节 mtime 6月 28 23:01
├── 116-arm64-dts-mediatek-mt7622-readd-syscon-to-pciesys-no.patch    1235 字节 mtime 6月 28 23:01
├── 121-hack-spi-nand-1b-bbm.patch                         645 字节 mtime 6月 28 23:01
├── 130-dts-mt7629-add-snand-support.patch                2286 字节 mtime 6月 28 23:01
├── 131-dts-mt7622-add-snand-support.patch                1237 字节 mtime 6月 28 23:01
├── 140-dts-fix-wmac-support-for-mt7622-rfb1.patch         435 字节 mtime 6月 28 23:01
├── 150-dts-mt7623-eip97-inside-secure-support.patch       786 字节 mtime 6月 28 23:01
├── 160-dts-mt7623-bpi-r2-earlycon.patch                   353 字节 mtime 6月 28 23:01
├── 161-dts-mt7623-bpi-r2-mmc-device-order.patch           227 字节 mtime 6月 28 23:01
├── 162-dts-mt7623-bpi-r2-led-aliases.patch                720 字节 mtime 6月 28 23:01
├── 163-dts-mt7623-bpi-r2-ethernet-alias.patch             265 字节 mtime 6月 28 23:01
├── 164-dts-mt7623-bpi-r2-rootdisk-for-fitblk.patch       1147 字节 mtime 6月 28 23:01
├── 190-arm64-dts-mediatek-mt7622-fix-GICv2-range.patch   5011 字节 mtime 6月 28 23:01
├── 193-dts-mt7623-thermal_zone_fix.patch                 1693 字节 mtime 6月 28 23:01
├── 194-dts-mt7968a-add-ramoops.patch                      473 字节 mtime 6月 28 23:01
├── 195-dts-mt7986a-bpi-r3-leds-port-names-and-wifi-eeprom.patch    13284 字节 mtime 6月 28 23:01
├── 196-dts-mt7986a-bpi-r3-use-all-ubi-nand-layout.patch    2610 字节 mtime 6月 28 23:01
├── 200-phy-phy-mtk-tphy-Add-hifsys-support.patch          1973 字节 mtime 6月 28 23:01
├── 218-pinctrl-mediatek-mt7981-add-additional-uart-groups.patch    2965 字节 mtime 6月 28 23:01
├── 240-pinctrl-mediatek-add-support-for-MT7988-SoC.patch   919 字节 mtime 6月 28 23:01
├── 244-v6.8-dt-bindings-arm-mediatek-move-ethsys-controller-conv.patch    3384 字节 mtime 6月 28 23:01
├── 245-v6.8-dt-bindings-reset-mediatek-add-MT7988-ethwarp-reset-.patch    1359 字节 mtime 6月 28 23:01
├── 246-v6.8-dt-bindings-clock-mediatek-add-MT7988-clock-IDs.patch    9972 字节 mtime 6月 28 23:01
├── 247-v6.8-dt-bindings-clock-mediatek-add-clock-controllers-of-.patch    7614 字节 mtime 6月 28 23:01
├── 248-v6.8-clk-mediatek-add-pcw_chg_bit-control-for-PLLs-of-MT7.patch    1781 字节 mtime 6月 28 23:01
├── 249-v6.8-clk-mediatek-add-drivers-for-MT7988-SoC.patch    47280 字节 mtime 6月 28 23:01
├── 250-clk-mediatek-add-infracfg-reset-controller-for-mt798.patch    1857 字节 mtime 6月 28 23:01
├── 250-dt-bindings-reset-mediatek-add-MT7988-reset-IDs.patch     809 字节 mtime 6月 28 23:01
├── 251-v6.8-watchdog-mediatek-mt7988-add-wdt-support.patch    3977 字节 mtime 6月 28 23:01
├── 252-clk-mediatek-mt7988-infracfg-fix-clocks-for-2nd-PCIe.patch    1317 字节 mtime 6月 28 23:01
├── 253-pinctrl-mediatek-mt7981-add-additional-uart-group.patch    2681 字节 mtime 6月 28 23:01
├── 254-pinctrl-mediatek-mt7981-add-additional-emmc-group.patch    3413 字节 mtime 6月 28 23:01
├── 255-clk-mediatek-mt7988-infracfg-SPI0-clocks-are-not-critical.patch    3495 字节 mtime 6月 28 23:01
├── 330-snand-mtk-bmt-support.patch                        808 字节 mtime 6月 28 23:01
├── 331-mt7622-rfb1-enable-bmt.patch                       281 字节 mtime 6月 28 23:01
├── 340-mtd-spinand-Add-support-for-the-Fidelix-FM35X1GA.patch    4274 字节 mtime 6月 28 23:01
├── 340-mtd-spinand-Support-dosilicon.patch               13164 字节 mtime 8月 5 00:58
├── 350-21-cpufreq-mediatek-Add-support-for-MT7988.patch   2482 字节 mtime 6月 28 23:01
├── 351-pinctrl-add-mt7988-pd-pulltype-support.patch      2379 字节 mtime 6月 28 23:01
├── 400-crypto-add-eip97-inside-secure-support.patch      1059 字节 mtime 6月 28 23:01
├── 401-crypto-fix-eip97-cache-incoherent.patch            988 字节 mtime 6月 28 23:01
├── 410-bt-mtk-serial-fix.patch                           1170 字节 mtime 6月 28 23:01
├── 431-drivers-spi-mt65xx-Move-chip_config-to-driver-s-priv.patch    4148 字节 mtime 6月 28 23:01
├── 432-drivers-spi-Add-support-for-dynamic-calibration.patch    6496 字节 mtime 6月 28 23:01
├── 433-drivers-spi-mem-Add-spi-calibration-hook.patch    1356 字节 mtime 6月 28 23:01
├── 434-drivers-spi-mt65xx-Add-controller-s-calibration-para.patch    1365 字节 mtime 6月 28 23:01
├── 435-drivers-mtd-spinand-Add-calibration-support-for-spin.patch    2212 字节 mtime 6月 28 23:01
├── 436-drivers-mtd-spi-nor-Add-calibration-support-for-spi-.patch    1666 字节 mtime 6月 28 23:01
├── 450-nvmem-add-layout-for-Adtran-devices.patch         4981 字节 mtime 6月 28 23:01
├── 500-gsw-rtl8367s-mt7622-support.patch                  773 字节 mtime 6月 28 23:01
├── 601-PCI-mediatek-Assert-PERST-for-100ms-for-power-and-cl.patch    1310 字节 mtime 6月 28 23:01
├── 602-arm64-dts-mediatek-add-mt7622-pcie-slot-node.patch     531 字节 mtime 6月 28 23:01
├── 610-pcie-mediatek-fix-clearing-interrupt-status.patch      794 字节 mtime 6月 28 23:01
├── 611-pcie-mediatek-gen3-PERST-for-100ms.patch           572 字节 mtime 6月 28 23:01
├── 613-netfilter-optional-tcp-window-check.patch         2802 字节 mtime 6月 28 23:01
├── 615-phy-phy-mtk-xsphy-support-type-switch-by-pericfg.patch    4499 字节 mtime 6月 28 23:01
├── 700-arm64-kernel-add-memdump-on-panic.patch           9606 字节 mtime 6月 28 23:01
├── 710-pci-pcie-mediatek-add-support-for-coherent-DMA.patch    2547 字节 mtime 6月 28 23:01
├── 721-dts-mt7622-mediatek-fix-300mhz.patch               884 字节 mtime 6月 28 23:01
├── 722-remove-300Hz-to-prevent-freeze.patch               763 字节 mtime 6月 28 23:01
├── 732-net-phy-mxl-gpy-don-t-use-SGMII-AN-if-using-phylink.patch    2199 字节 mtime 6月 28 23:01
├── 733-01-net-phy-mediatek-Re-organize-MediaTek-ethernet-phy-d.patch    109061 字节 mtime 6月 28 23:01
├── 733-02-net-phy-mediatek-Fix-spelling-errors-and-rearrange-v.patch     2181 字节 mtime 6月 28 23:01
├── 733-03-net-phy-mediatek-Move-LED-helper-functions-into-mtk-.patch    22775 字节 mtime 6月 28 23:01
├── 733-04-net-phy-mediatek-Improve-readability-of-mtk-phy-lib..patch     2359 字节 mtime 6月 28 23:01
├── 733-05-net-phy-mediatek-Integrate-read-write-page-helper-fu.patch     4673 字节 mtime 6月 28 23:01
├── 733-06-net-phy-mediatek-Hook-LED-helper-functions-in-mtk-ge.patch     4399 字节 mtime 6月 28 23:01
├── 733-07-net-phy-mediatek-add-MT7530-MT7531-s-PHY-ID-macros.patch     1791 字节 mtime 6月 28 23:01
├── 733-08-net-phy-mediatek-Change-mtk-ge-soc.c-line-wrapping.patch     7991 字节 mtime 6月 28 23:01
├── 733-09-net-phy-mediatek-Add-token-ring-access-helper-functi.patch    21355 字节 mtime 6月 28 23:01
├── 733-11-net-phy-add-driver-for-built-in-2.5G-ethernet-PHY-on.patch    14309 字节 mtime 6月 28 23:01
├── 734-net-phy-add-Airoha-EN8801SC-PHY.patch             1185 字节 mtime 6月 28 23:01
├── 735-net-phy-realtek-rtl8261n.patch                     601 字节 mtime 6月 28 23:01
├── 736-net-pcs-mtk_usxgmii-add-polarity-control.patch    1838 字节 mtime 6月 28 23:01
├── 737-net-dsa-add-Airoha-AN8855.patch                  12394 字节 mtime 6月 28 23:01
├── 738-net-phylink-move-phylink_pcs_neg_mode.patch       5750 字节 mtime 6月 28 23:01
├── 739-net-add-negotiation-of-in-band-capabilities.patch 41901 字节 mtime 6月 28 23:01
├── 740-net-phy-allow-custom-led-names.patch              1121 字节 mtime 6月 28 23:01
├── 790-net-phy-realtek-add-led-link-select-for-RTL8221.patch     2700 字节 mtime 6月 28 23:01
├── 806-v6.9-pwm-mediatek-add-support-for-MT7988.patch    1796 字节 mtime 6月 28 23:01
├── 830-v6.7-39-thermal-lvts-Convert-to-platform-remove-callback-ret.patch     2149 字节 mtime 6月 28 23:01
├── 830-v6.7-40-thermal-drivers-mediatek-lvts_thermal-Make-coeff-con.patch     6880 字节 mtime 6月 28 23:01
├── 830-v6.7-41-dt-bindings-thermal-mediatek-Add-LVTS-thermal-sensor.patch     1220 字节 mtime 6月 28 23:01
├── 830-v6.7-42-thermal-drivers-mediatek-lvts_thermal-Add-mt7988-sup.patch     2956 字节 mtime 6月 28 23:01
├── 830-v6.7-43-thermal-drivers-mediatek-lvts_thermal-Fix-error-chec.patch     1150 字节 mtime 6月 28 23:01
├── 830-v6.7-45-thermal-drivers-mediatek-lvts_thermal-Add-suspend-an.patch     2381 字节 mtime 6月 28 23:01
├── 830-v6.7-46-dt-bindings-thermal-mediatek-Add-LVTS-thermal-contro.patch     1761 字节 mtime 6月 28 23:01
├── 830-v6.7-47-thermal-drivers-mediatek-lvts_thermal-Add-mt8192-sup.patch     4743 字节 mtime 6月 28 23:01
├── 830-v6.7-48-thermal-drivers-mediatek-lvts_thermal-Update-calibra.patch     3222 字节 mtime 6月 28 23:01
├── 855-i2c-mt65xx-allow-optional-pmic-clock.patch        1758 字节 mtime 6月 28 23:01
├── 860-v6.7-07-ASoC-mediatek-mt7986-drop-the-remove-callback-of-mt7.patch     1473 字节 mtime 6月 28 23:01
├── 860-v6.7-08-ASoC-mediatek-mt7986-remove-the-mt7986_wm8960_priv-s.patch     3371 字节 mtime 6月 28 23:01
├── 860-v6.7-09-ASoC-mediatek-mt7986-add-sample-rate-checker.patch     1659 字节 mtime 6月 28 23:01
├── 861-pending-10-ASoC-mediatek-mt7986-silence-error-in-case-of-EPROBE.patch     894 字节 mtime 6月 28 23:01
├── 862-arm64-dts-mt7986-add-afe.patch                    1329 字节 mtime 6月 28 23:01
├── 863-arm64-dts-mt7986-add-sound-wm8960.patch           1165 字节 mtime 6月 28 23:01
├── 864-arm64-dts-mt7986-add-sound-overlay-for-bpi-r3.patch     1726 字节 mtime 6月 28 23:01
├── 900-dts-mt7622-bpi-r64-aliases-for-dtoverlay.patch    1318 字节 mtime 6月 28 23:01
├── 9010-iwconfig-wireless-rate-fix.patch                  761 字节 mtime 6月 28 23:01
├── 901-arm-add-cmdline-override.patch                    1753 字节 mtime 6月 28 23:01
├── 910-dts-mt7622-bpi-r64-wifi-eeprom.patch               861 字节 mtime 6月 28 23:01
├── 911-dts-mt7622-bpi-r64-add-rootdisk.patch             2163 字节 mtime 6月 28 23:01
├── 930-spi-mt65xx-enable-sel-clk.patch                    595 字节 mtime 6月 28 23:01
├── 940-net-ethernet-mtk_wed-rename-mtk_wed_get_memory_regio.patch     1363 字节 mtime 6月 28 23:01
├── 941-arm64-dts-mt7986-move-cpuboot-in-a-dedicated-node.patch     1958 字节 mtime 6月 28 23:01
├── 942-net-ethernet-mtk_wed-move-cpuboot-in-a-dedicated-dts.patch     3618 字节 mtime 6月 28 23:01
├── 943-net-ethernet-mtk_wed-move-ilm-a-dedicated-dts-node.patch     2436 字节 mtime 6月 28 23:01
├── 944-net-ethernet-mtk_wed-move-dlm-a-dedicated-dts-node.patch     1942 字节 mtime 6月 28 23:01
├── 945-arm64-dts-mt7986-move-ilm-in-a-dedicated-node.patch     2632 字节 mtime 6月 28 23:01
├── 946-arm64-dts-mt7986-move-dlm-in-a-dedicated-node.patch     2531 字节 mtime 6月 28 23:01
├── 950-smartrg-i2c-led-driver.patch                      1121 字节 mtime 6月 28 23:01
└── 960-asus-hack-u-boot-ignore-mtdparts.patch            1842 字节 mtime 6月 28 23:01
```

（第一半完，共 125 个文件。以下为第二半：999 编号系列，共 200 个文件。）

排序现象就地标注：本清单顺序照抄当次 ls -l 输出；其中 `9991-`、`9992-`、`9993.patch`、`9994-`…`9999`、`99999-` 等无连字号编号文件穿插在 999 系列之间、以及同号双补丁的先后次序，均为该输出原样（locale 排序所致），非登记错乱。

```
├── 999-1700-v6.8-net-phy-2p5g-eee-backport-read-support-link-mode-from-PMA.patch     5197 字节 mtime 6月 28 23:01
├── 999-1701-v6.8-net-phy-2p5g-eee-backport-ethtool-Add-forced-speed-to-supported-link-modes-map.patch     3907 字节 mtime 6月 28 23:01
├── 999-1702-v6.8-net-phy-2p5g-eee-backport-untangle-the-linkmode-and-ethtool-headers.patch     4244 字节 mtime 6月 28 23:01
├── 999-1703-v6.9-net-phy-2p5g-eee-backport-ethtool-switch-EEE-netlink-interface-to-use-EEE-linkmode-bitmaps.patch    70858 字节 mtime 6月 28 23:01
├── 999-1704-v6.9-net-phy-2p5g-eee-backport-net-phy-add-support-for-the-EEE-2-registers.patch     7147 字节 mtime 6月 28 23:01
├── 999-1705-v6.9-net-phy-2p5g-eee-backport-net-phy-Add-BaseT1-auto-negotiation-constants.patch     1155 字节 mtime 6月 28 23:01
├── 999-1706-v6.9-net-phy-2p5g-eee-backport-net-phy-Support-100-1000BT1-linkmode-advertisements.patch     1541 字节 mtime 6月 28 23:01
├── 999-1707-v6.9-net-phy-2p5g-eee-backport-net-phy-c45-detect-100-1000BASE-T1-linkmode-advertis.patch     1117 字节 mtime 6月 28 23:01
├── 999-1708-v6.9-net-phy-2p5g-eee-backport-net-phy-simplify-genphy_c45_ethtool_set_eee.patch     1644 字节 mtime 6月 28 23:01
├── 999-1709-v6.9-net-phy-2p5g-eee-backport-net-ethernet-Rework-EEE.patch     8369 字节 mtime 6月 28 23:01
├── 999-1710-v6.9-net-phy-2p5g-eee-backport-net-phy-add-and-use-helper-phy_advertise_eee_all.patch     1462 字节 mtime 6月 28 23:01
├── 999-1711-v6.9-net-phy-2p5g-eee-backport-net-phy-respect-cached-advertising-when-re-enabling-EEE.patch     1306 字节 mtime 6月 28 23:01
├── 999-1712-v6.13-net-phy-2p5g-eee-backport-net-phy-remove-genphy_config_eee_advert.patch     2601 字节 mtime 6月 28 23:01
├── 999-1713-v6.13-net-phy-2p5g-eee-backport-net-simplify-eeecfg_mac_can_tx_lpi.patch      974 字节 mtime 6月 28 23:01
├── 999-1714-v6.13-net-phy-2p5g-eee-backport-net-phy-c45-don-t-use-temporary-linkmode-bitmaps-in-genphy_c45_ethtool_get_eee.patch     1620 字节 mtime 6月 28 23:01
├── 999-1715-v6.13-net-phy-2p5g-eee-backport-net-phy-switch-eee_broken_modes-to-linkmode-bitmap-and-add-accessor.patch     3868 字节 mtime 6月 28 23:01
├── 999-1716-v6.13-net-phy-2p5g-eee-backport-net-phy-fix-phylib-s-dual-eee_enabled.patch     3080 字节 mtime 6月 28 23:01
├── 999-1717-v6.9-net-phy-2p5g-phy-backport-net-phy-simplify-a-check-in-phy_check_link_status.patch     1293 字节 mtime 6月 28 23:01
├── 999-1718-v6.12-net-phy-2p5g-phy-backport-net-phy-Add-phy-library-support-to-check-supported-list-when-autoneg-is-enabled.patch     1167 字节 mtime 6月 28 23:01
├── 999-1719-v6.12-net-phy-2p5g-phy-backport-net-phy-Check-for-read-errors-in-SIOCGMIIREG.patch     2698 字节 mtime 6月 28 23:01
├── 999-1720-v6.13-net-phy-2p5g-phy-backport-net-phy-ensure-that-genphy_c45_an_config_eee_aneg-se.patch     2871 字节 mtime 6月 28 23:01
├── 999-1721-v6.13-net-phy-2p5g-eee-backport-net-phy-fix-phy_ethtool_set_eee-incorrectly-enabling.patch     4476 字节 mtime 6月 28 23:01
├── 999-1722-v6.14-net-phy-2p5g-eee-backport-net-phylib-eee-cleanups.patch     3629 字节 mtime 6月 28 23:01
├── 999-1723-v6.10-net-phy-sfp-allow-use-2500base-X-for-2500base-T-modules.patch      954 字节 mtime 6月 28 23:01
├── 9991-dsa-hnat.patch                                   927 字节 mtime 6月 28 23:01
├── 999-2000-arm64-dts-mt7988-move-phys-to-sgmiipcs-and-usxgmiisy.patch     1999 字节 mtime 6月 28 23:01
├── 999-2001-arm64-dts-mt7988-aqr-10gphy-disable-eee.patch     2717 字节 mtime 6月 28 23:01
├── 999-2002-arm64-dts-mt7988-increase-mdc-for-aqr-10gphy.patch     3883 字节 mtime 6月 28 23:01
├── 999-2003-arm64-dts-mt7988-use-software-reset-for-aqr-10gphy.patch     3101 字节 mtime 6月 28 23:01
├── 999-2004-arm64-dts-mt7988-fix-typo-for-the-LAN-and-WAN-MAC-address.patch     1198 字节 mtime 6月 28 23:01
├── 999-2005-arm64-dts-mt7988-add-cpufreq-cooling-device.patch     2436 字节 mtime 6月 28 23:01
├── 999-2100-thermal-mediatek-add-mt7988-lvts-support.patch    27923 字节 mtime 6月 28 23:01
├── 999-2101-thermal-mediatek-add-mt7987-lvts-support.patch    5650 字节 mtime 6月 28 23:01
├── 999-2133-pwm-mediatek-add-longer-period-support.patch      2847 字节 mtime 6月 28 23:01
├── 999-2135-add-pwm-feature-for-mt7987.patch             1716 字节 mtime 6月 28 23:01
├── 999-2136-add-pwm-hw-breathing-light-feature.patch     6709 字节 mtime 6月 28 23:01
├── 999-2601-net-pcs-mtk-lynxi-add-pextp-reset.patch      4746 字节 mtime 6月 28 23:01
├── 999-2602-net-pcs-mtk_usxgmii-add-pextp-reset.patch    3154 字节 mtime 6月 28 23:01
├── 999-2603-net-pcs-mtk-lynxi-add-1000BASEX-autoneg.patch      996 字节 mtime 6月 28 23:01
├── 999-2604-net-pcs-mtk_lynxi-add-mt7987-support.patch   1526 字节 mtime 6月 28 23:01
├── 999-2605-net-pcs-mtk-lynxi-add-autoneg-off.patch      3240 字节 mtime 6月 28 23:01
├── 999-2606-net-pcs-mtk-lynxi-correct-power-down-setting.patch      886 字节 mtime 6月 28 23:01
├── 999-2607-net-pcs-mtk-lynxi-add-individual-polarity-control.patch     4836 字节 mtime 6月 28 23:01
├── 999-2608-net-pcs-mtk-lynxi-add-phya-tx-rx-clock-path.patch     4407 字节 mtime 6月 28 23:01
├── 999-2700-crypto-add-eip197-inside-secure-support-for-kernel-6.6.patch     2244 字节 mtime 6月 28 23:01
├── 999-2700-net-ethernet-mtk_eth_soc-add-mdio-reset-delay.patch     1355 字节 mtime 6月 28 23:01
├── 999-2701-crypto-add-aead-3des-md5.patch               3325 字节 mtime 6月 28 23:01
├── 999-2701-net-ethernet-mtk_eth_soc-remove-pextp-reset.patch     3668 字节 mtime 6月 28 23:01
├── 999-2702-crypto-avoid-rcu-stall.patch                 1189 字节 mtime 6月 28 23:01
├── 999-2702-net-ethernet-mtk_eth_soc-revise-xgmac-force-mode.patch     4057 字节 mtime 6月 28 23:01
├── 999-2704-net-ethernet-mtk_eth_soc-revise-mdc-divider-configur.patch     3494 字节 mtime 6月 28 23:01
├── 999-2705-net-ethernet-mtk_eth_soc-support-proprietary-debugfs.patch    10947 字节 mtime 6月 28 23:01
├── 999-2706-net-ethernet-mtk_eth_soc-support-forced-reset-contro.patch     2183 字节 mtime 6月 28 23:01
├── 999-2707-net-ethernet-mtk_eth_soc-add-hw-dump-for-forced-rese.patch     5927 字节 mtime 6月 28 23:01
├── 999-2708-net-ethernet-mtk_eth_soc-support-ethernet-passive-mu.patch     8680 字节 mtime 6月 28 23:01
├── 999-2709-net-ethernet-mtk_eth_soc-fix-panic-issue-with-napi_enable.patch     2465 字节 mtime 6月 28 23:01
├── 999-2710-net-ethernet-mtk_eth_soc-add-rss-lro-reg.patch     4174 字节 mtime 6月 28 23:01
├── 999-2711-net-ethernet-mtk_eth_soc-add-rss-support.patch    38845 字节 mtime 6月 28 23:01
├── 999-2712-net-ethernet-mtk_eth_soc-add-lro-support.patch    18546 字节 mtime 6月 28 23:01
├── 999-2713-net-ethernet-mtk_eth_soc-refactor-SER-monitor.patch    11164 字节 mtime 6月 28 23:01
├── 999-2714-net-ethernet-mtk_eth_soc-add-EEE-support-for-GMAC.patch     5635 字节 mtime 6月 28 23:01
├── 999-2715-net-fix-eee-struct-for-mtk-eth-soc-and-net-dsa-due-to-eee-backport.patch     1385 字节 mtime 6月 28 23:01
├── 999-2716-net-ethernet-mtk_eth_soc-add-mt7987-support.patch    16712 字节 mtime 6月 28 23:01
├── 999-2717-net-ethernet-mtk_eth_soc-convert-cap_bit-in-mtk_eth_.patch      899 字节 mtime 6月 28 23:01
├── 999-2718-net-ethernet-mtk_eth_soc-add-GLO_MEM-support-for-lro.patch    12791 字节 mtime 6月 28 23:01
├── 999-2719-net-ethernet-mtk_eth_soc-change-napi-poll-weight.patch     2362 字节 mtime 6月 28 23:01
├── 999-2720-net-ethernet-mtk_eth_soc-refactor-PSE-PPE-port-link-.patch     3467 字节 mtime 6月 28 23:01
├── 999-2721-net-ethernet-mtk_eth_soc-add-ETH-ports-link-down-flo.patch     4799 字节 mtime 6月 28 23:01
├── 999-2722-net-ethernet-mtk_eth_soc-add-HQoS-configuration-restore.patch     4287 字节 mtime 6月 28 23:01
├── 999-2723-net-ethernet-mtk_eth_soc-revise-hardware-configuration-for-mt7987.patch     2934 字节 mtime 6月 28 23:01
├── 999-2724-net-ethernet-mtk_eth_soc-add-mtk_validate_sram_range.patch    11329 字节 mtime 6月 28 23:01
├── 999-2725-net-ethernet-mtk_eth_soc-change-default-rx-buffer-length.patch     5498 字节 mtime 6月 28 23:01
├── 999-2726-net-ethernet-mtk_eth_soc-add-9k-jumbo-frame-support.patch     4675 字节 mtime 6月 28 23:01
├── 999-2727-net-ethernet-mtk_eth_soc-add-non-DSA-devices-handling.patch     2059 字节 mtime 6月 28 23:01
├── 999-2728-net-ethernet-mtk_eth_soc-add-2500Mbps-maximum-rate-limit.patch     2046 字节 mtime 6月 28 23:01
├── 999-2729-net-ethernet-mtk_eth_soc-record-both-the-GMAC-and-XGMAC.patch     1326 字节 mtime 6月 28 23:01
├── 999-2730-net-ethernet-mtk_eth_soc-record-PPPQ-status-in-the-mtk_qdma_shaper.patch     4041 字节 mtime 6月 28 23:01
├── 999-2730-net-pptp-bypass-seq-check.patch               955 字节 mtime 6月 28 23:01
├── 999-2731-per-vlan-gtk-support.patch                   1577 字节 mtime 6月 28 23:01
├── 999-2733-add-netlink-support-for-dsa.patch           15128 字节 mtime 6月 28 23:01
├── 999-2735-netfilter-nf_flow_table-support-hw-offload-through-v.patch     2408 字节 mtime 6月 28 23:01
├── 999-2736-net-8021q-support-hardware-flow-table-offload.patch     1885 字节 mtime 6月 28 23:01
├── 999-2737-net-bridge-support-hardware-flow-table-offload.patch     1964 字节 mtime 6月 28 23:01
├── 999-2738-net-pppoe-support-hardware-flow-table-offload.patch     4251 字节 mtime 6月 28 23:01
├── 999-2739-net-dsa-support-hardware-flow-table-offload.patch     2304 字节 mtime 6月 28 23:01
├── 999-2740-net-macvlan-support-hardware-flow-table-offload.patch     1819 字节 mtime 6月 28 23:01
├── 999-2741-mtkhnat-add-support-for-virtual-interface-a.patch     4506 字节 mtime 6月 28 23:01
├── 999-2742-mtkhnat-tnl-interface-offload-check.patch.patch     2306 字节 mtime 6月 28 23:01
├── 999-2743-mtkhnat-ipv6-fix-pskb-expand-head-limitatio.patch     1126 字节 mtime 6月 28 23:01
├── 999-2744-mtk-gso-skb-headroom-copy.patch               980 字节 mtime 6月 28 23:01
├── 999-2745-mtkhnat-add-mtkhnat-driver-support.patch     4249 字节 mtime 6月 28 23:01
├── 999-2746-mt7531-dsa-iphy-fine-tuning.patch           11903 字节 mtime 6月 28 23:01
├── 999-2746-mtkhnat-add-support-ppe-flow-check-interrupt.patch      541 字节 mtime 6月 28 23:01
├── 999-2747-crypto-eth-inline.patch                      1447 字节 mtime 6月 28 23:01
├── 999-2747-net-ethernet-mtk_eth_soc-add-proprietary-SER-flow.patch     2419 字节 mtime 6月 28 23:01
├── 999-2750-net-phy-aquantia-add-frmware-load-to-config_init.patch      947 字节 mtime 6月 28 23:01
├── 999-2751-net-phy-aquantia-add-mib-debugfs.patch       8447 字节 mtime 6月 28 23:01
├── 999-2752-net-phy-aquantia-add-cux3410.patch           4490 字节 mtime 6月 28 23:01
├── 999-2753-net-phy-sfp-support-additional-RollBall-modules.patch     1550 字节 mtime 6月 28 23:01
├── 999-2754-net-phy-sfp-support-shared-mod-def0-gpio.patch     1573 字节 mtime 6月 28 23:01
├── 999-2755-add-mt753x-gsw-support.patch                  898 字节 mtime 6月 28 23:01
├── 999-2756-net-dsa-change-mt753x-agetime-setting-method.patch     1645 字节 mtime 6月 28 23:01
├── 999-2757-net-dsa-add-netlink-support-for-an8855.patch      5897 字节 mtime 6月 28 23:01
├── 999-2758-net-dsa-add-mxl862xx-special-tag-support.patch     2351 字节 mtime 6月 28 23:01
├── 999-2759-net-dsa-add-mxl862xx-dsa-driver.patch          907 字节 mtime 6月 28 23:01
├── 999-2760-net-phy-mediatek-add-i2p5g-support-for-mt7987.patch    14823 字节 mtime 6月 28 23:01
├── 999-2761-net-phy-check-an-complete-during-get-lpa-eee.patch      623 字节 mtime 6月 28 23:01
├── 999-2762-net-phy-sfp-add-debug-information.patch      7807 字节 mtime 6月 28 23:01
├── 999-2763-net-phy-marvell-add-features-callback-for-88E1111.patch      833 字节 mtime 6月 28 23:01
├── 999-2764-net-phy-sfp-add-some-FS-copper-SFP-fixes.patch     2948 字节 mtime 6月 28 23:01
├── 999-2765-net-phy-sfp-add-some-checksum-fail-SFP-war.patch     3170 字节 mtime 6月 28 23:01
├── 999-2766-net-phy-airoha-add-an8801sb.patch            1275 字节 mtime 6月 28 23:01
├── 999-2768-net-phy-add-an8855-gsw-support.patch          936 字节 mtime 6月 28 23:01
├── 999-2769-net-phy-aquantia-add-software-reset-to-aqr107_probe.patch     1918 字节 mtime 6月 28 23:01
├── 999-2770-net-phy-add-mxl862xx-built-in-phy-support.patch     4423 字节 mtime 6月 28 23:01
├── 999-2771-net-ethernet-mtk_eth_soc-add-unregister-notifier.patch     1159 字节 mtime 6月 28 23:01
├── 999-2772-net-dsa-fix-vlan-del-to-override-fid.patch        606 字节 mtime 6月 28 23:01
├── 999-2773-net-ethernet-mtk_eth_soc-add-dynamic-rx-buffer-adjustment-support.patch     5429 字节 mtime 6月 28 23:01
├── 999-2774-net-ethernet-mtk_eth_soc-add-tx-ring-full-event-counter.patch     2076 字节 mtime 6月 28 23:01
├── 999-2775-rz-net-ethernet-mtk_eth_soc-restore-max-mtu-init-in-mtk_add_mac.patch     1868 字节 mtime 8月 4 11:01 【文件名带 rz 前缀段】
├── 999-2776-net-phy-mediatek-2p5ge-add-sysfs-support-and-fix-led.patch    39926 字节 mtime 6月 28 23:01
├── 999-2800-trng-driver-porting.patch                    4676 字节 mtime 6月 28 23:01
├── 999-2903-mtk-enhance.patch                            9954 字节 mtime 6月 28 23:01
├── 9992-dsa-exthnat-fix.patch                           2989 字节 mtime 6月 28 23:01
├── 999-3000-netfilter-add-bridging-support-to-xt_FLOWOFFLOAD.patch    13066 字节 mtime 6月 28 23:01
├── 999-3001-net-ethernet-mtk_ppe-change-to-internal-ppe-debugfs.patch     4221 字节 mtime 6月 28 23:01
├── 999-3002-net-ethernet-mtk_ppe-keep-sp-in-the-info1.patch     2769 字节 mtime 6月 28 23:01
├── 999-3003-net-ethernet-mtk_ppe-change-to-internal-QoS-mode.patch     9886 字节 mtime 6月 28 23:01
├── 999-3004-netfilter-add-DSCP-learning-flow-to-xt_FLOWOFFLOAD.patch    18624 字节 mtime 6月 28 23:01
├── 999-3005-netfilter-add-DEV_PATH_MTK_WDMA-path-to-xt_FLOWOFFLO.patch     1069 字节 mtime 6月 28 23:01
├── 999-3006-netfilter-add-ftnetlink-support.patch        9970 字节 mtime 6月 28 23:01
├── 999-3007-net-ethernet-mtk_ppe-add-roaming-handler.patch    11236 字节 mtime 6月 28 23:01
├── 999-3008-net-ethernet-mtk_ppe-enable-CS0_PIPE-and-SRH_CACHE_F.patch     1767 字节 mtime 6月 28 23:01
├── 999-3009-net-ethernet-mtk_ppe-fix-typo-for-enabling-MIB-cache.patch      984 字节 mtime 6月 28 23:01
├── 999-3010-net-ethernet-mtk_ppe-dispatch-short-packets-a-high-p.patch     7142 字节 mtime 6月 28 23:01
├── 999-3011-net-ethernet-mtk_ppe-change-TCP-UDP-aging-out-time.patch     1596 字节 mtime 6月 28 23:01
├── 999-3012-net-ethernet-mtk_ppe-delete-ib2-mcast-bit-from-ppe-e.patch     1108 字节 mtime 6月 28 23:01
├── 999-3013-net-ethernet-mtk_ppe-add-PPE-cache-preserved-line-lo.patch    10421 字节 mtime 6月 28 23:01
├── 999-3014-netfilter-add-bridging-support-to-the-nft_flow_offload.patch    10030 字节 mtime 6月 28 23:01
├── 999-3015-netfilter-add-DEV_PATH_MTK_WDMA-path-to-nft_flow_offload.patch     1117 字节 mtime 6月 28 23:01
├── 999-3016-netfilter-add-DSCP-learning-flow-to-nft_flow_offload.patch     3295 字节 mtime 6月 28 23:01
├── 999-3017-netfilter-fix-memory-leak-issue-for-the-xt_FLOWOFFLOAD.patch     1604 字节 mtime 6月 28 23:01
├── 999-3018-netfilter-fix-memory-leak-issue-for-the-nft_flow_offload.patch     1469 字节 mtime 6月 28 23:01
├── 999-3019-net-ethernet-mtk_ppe-add-adaptive-PPPQ-mode.patch     6039 字节 mtime 6月 28 23:01
├── 999-3020-flow-offload-add-mtkhnat-macvlan-support.patch     2591 字节 mtime 6月 28 23:01
├── 999-3021-net-ethernet-mtk_ppe-add-tport_idx-for-QoS-on-MT7988.patch     1705 字节 mtime 6月 28 23:01
├── 999-3022-net-ethernet-mtk_ppe-add-keep-dscp-toggle.patch     6185 字节 mtime 6月 28 23:01
├── 999-3050-mtk-wed-add-dma-mask-limitation-and-GFP_DMA32-for-bo.patch     1396 字节 mtime 6月 28 23:01
├── 999-3051-fix-SER-case-call-trace-due-to-double-free-hwrro-buf.patch      703 字节 mtime 6月 28 23:01
├── 999-3052-refactor-mtk_wed_assgin-not-base-on-pci-domain.patch     1823 字节 mtime 6月 28 23:01
├── 999-3053-fix-wdma-rx-hang-on-wed1-after-SER.patch     1557 字节 mtime 6月 28 23:01
├── 999-3054-Fix-reinsert-wifi-module-cause-memory-leak-issue.patch     2572 字节 mtime 6月 28 23:01
├── 999-3055-Fix-Eagle-mlo-tx-T.P-too-low-issue.patch      909 字节 mtime 6月 28 23:01
├── 999-3056-mtk-wed-add-mt7992-hw-path-support.patch     3497 字节 mtime 6月 28 23:01
├── 999-3057-dts-88d-option-type-2-support.patch           665 字节 mtime 6月 28 23:01
├── 999-3058-mtk-wed-add-hwpath-wmm-support.patch         4815 字节 mtime 6月 28 23:01
├── 999-3059-extended-wed-debugfs.patch                   32765 字节 mtime 6月 28 23:01
├── 999-3060-Refactor-RRO_RX_D_DRV-init-flow.patch         819 字节 mtime 6月 28 23:01
├── 999-3061-add-mt7987-hwpath-support.patch             63082 字节 mtime 6月 28 23:01
├── 999-3062-net-ethernet-mtk_wed-add-ppe-drop.patch      4103 字节 mtime 6月 28 23:01
├── 999-3064-net-ethernet-mtk_wed-add-WDMA-disable-flow-to-WiFi-L.patch     2277 字节 mtime 6月 28 23:01
├── 999-3065-refactor-mtk_wed_irq_get-to-avoid-wed-status-false-a.patch      904 字节 mtime 6月 28 23:01
├── 999-3066-Refactor-wed-amsdu-init-value.patch           899 字节 mtime 6月 28 23:01
├── 999-3067-net-ethernet-mediatek-fix-build-warnings.patch     3984 字节 mtime 6月 28 23:01
├── 9993.patch                                            9788 字节 mtime 8月 5 00:58
├── 999-4100-mtk-tunnel-offload-support.patch              545 字节 mtime 6月 28 23:01
├── 9994-get-rid-of-stupid-mtd-NAND-warnings.patch         721 字节 mtime 6月 28 23:01
├── 9995-hack.patch                                       1972 字节 mtime 6月 28 23:01
├── 9996-ext-hnat.patch                                   2920 字节 mtime 6月 28 23:01
├── 9997-drop-hash.patch                                   912 字节 mtime 6月 28 23:01
├── 9998-dsa.patch                                        2551 字节 mtime 6月 28 23:01
├── 99999-hnat-extdevice-fix-fdberr.patch                 1005 字节 mtime 6月 28 23:01
├── 9999-reset.patch                                      7946 字节 mtime 6月 28 23:01
├── 999-clk-01-clk-mediatek-add-mt7987-clock-drivers-support.patch     1744 字节 mtime 6月 28 23:01
├── 999-clk-01-clk-mediatek-mt7988-mark-some-clks-as-critical.patch     4146 字节 mtime 6月 28 23:01
├── 999-clk-02-clk-mediatek-mt7988-mark-sej-clks-as-critical.patch      866 字节 mtime 6月 28 23:01
├── 999-clk-02-clk-mediatek-mt7988-mark-usb-pipe-clks-as-critical.patch      890 字节 mtime 6月 28 23:01
├── 999-cpufreq-01-cpufreq-add-support-to-adjust-cpu-volt-by-efuse-cali.patch     2965 字节 mtime 6月 28 23:01
├── 999-cpufreq-02-cpufreq-add-cpu-volt-correction-support-for-mt7988.patch      951 字节 mtime 6月 28 23:01
├── 999-cpufreq-03-mediatek-enable-using-efuse-cali-data-for-mt7988-cpu-volt.patch     1548 字节 mtime 6月 28 23:01
├── 999-cpufreq-04-cpufreq-add-support-to-fix-voltage-cpu.patch      625 字节 mtime 6月 28 23:01
├── 999-cpufreq-05-cpufreq-mediatek-Add-support-for-MT7987.patch     1024 字节 mtime 6月 28 23:01
├── 999-dual-boot-01-do-not-auto-mount-ubi-rootfs.patch        857 字节 mtime 6月 28 23:01
├── 999-dual-boot-02-ubi-allow-no-default-rootdev.patch        853 字节 mtime 6月 28 23:01
├── 999-dual-boot-03-fitblk-do-not-split-rootfs_data-if-required.patch      674 字节 mtime 6月 28 23:01
├── 999-fitblk-01-parse-and-mount-ramdisk.patch           1185 字节 mtime 6月 28 23:01
├── 999-pcie-01-pcie-mediatek-gen3-Add-PCIe-max-link-width-adjustment.patch     2923 字节 mtime 6月 28 23:01
├── 999-pcie-02-pcie-mediatek-gen3-Add-PCIe-IRQ-affinity-support.patch    15266 字节 mtime 6月 28 23:01
├── 999-pcie-03-pcie-mediatek-gen3-Add-WIFI-HW-reset-flow.patch     2802 字节 mtime 6月 28 23:01
├── 999-pcie-04-pcie-mediatek-gen3-Add-soft-off-and-soft-on-API.patch     3814 字节 mtime 6月 28 23:01
├── 999-pinctrl-01-pinctrl-mediatek-add-mt7987-pinctrl-support.patch     1475 字节 mtime 6月 28 23:01
├── 999-serial-01-tty-serial-8250-fix-clock-setting-for-mediatek-serial.patch     1163 字节 mtime 6月 28 23:01
├── 999-spi-01-fix-calibration-message.patch               828 字节 mtime 6月 28 23:01
├── 999-spi-nand-01-integrate-ONFI-and-CASN-manipulation.patch     3514 字节 mtime 6月 28 23:01
├── 999-spi-nand-02-Add-CASN-support.patch                34667 字节 mtime 6月 28 23:01
├── 999-spi-nor-01-fix-3B-4B-calibration.patch            1706 字节 mtime 6月 28 23:01
├── 999-spi-nor-02-fix-or-add-devices.patch                433 字节 mtime 6月 28 23:01
├── 999-tphy-01-phy-mtk-tphy-Add-PCIe-2-lane-efuse-support.patch     7260 字节 mtime 6月 28 23:01
├── 999-tphy-02-phy-mtk-tphy-add-auto-load-valid-check-mechanism.patch     6135 字节 mtime 6月 28 23:01
└── 999-tphy-03-phy-mtk-tphy-one-setting-of-TTSSC-Freq-Dev-for-all-IC-cases.patch     2208 字节 mtime 6月 28 23:01
```

计数核对（人工点数）：第二半共 200 个＝999-17xx 系列 24＋9991 一个＋999-20xx 系列 6＋21xx 系列 5＋26xx 系列 8＋27xx 系列 77＋2800 一个＋2903 一个＋9992 一个＋30xx 系列 40＋9993 一个＋4100 一个＋9994~9998 五个＋99999 一个＋9999 一个＋999-主题系列（clk 4＋cpufreq 5＋dual-boot 3＋fitblk 1＋pcie 4＋pinctrl 1＋serial 1＋spi 1＋spi-nand 2＋spi-nor 2＋tphy 3）27 个。两半合计 125＋200＝325，与辅助计数一致。

第 4 节至此全部完成。





## 5. 与旧测绘差异节

**对照对象**：`tmp/ai-sessions/20260822-全仓库目录树.txt`（2026-08-22 生成的全仓目录树，35917 行；每目录一行，登记深度＋直接文件数＋子目录数）。当次用 grep 提取其中 target 子树三段做对照：`target`/`target/linux` 根条目（2 行）、42 个未探索上游平台目录与外围四目录（46 行；不含 generic 与 mediatek——后者由下一段单独对照，前者的名称集合已在 linux 根条目处的 44 平台名逐一比对中覆盖）、mediatek 全子树（121 行）。

**对照口径与局限**：旧树只登记到目录级统计（直接文件数＋子目录数），不含文件名清单与字节数。因此本节只能对比"目录集合＋每目录计数"，文件名与字节级无从对比——此为旧树口径所限，非本次省略。

**对照结果：零差异**。逐项核对记录：

- `target/` 根层：旧树"直接文件 2，子目录 5"，与本档案第 2 节实测一致。
- `target/linux/`：旧树"直接文件 1，子目录 44"，与本档案第 3 节实测一致；44 个平台名逐一比对集合相同。
- `target/linux/mediatek/` 子树：旧树共 121 条目录条目（根 1＋子 120）。其中 95 条非历史条目与本档案第 4 节逐条比对——目录集合相同，且每个目录的直接文件数、子目录数均一致；其余 26 条为 mt7622/mt7623/mt7629 三历史平台的内部条目，本档案按深度分档未进内部（三平台各只占一行），无对应登记对象、不构成差异。关键抽样点全对上：dts 142 文件；patches-6.6 325 文件；image 8 文件；rtl8367c 58 .c／include 62 .h；files-6.6 各分支（boot/dts/mediatek 75、mt753x 20、mtk_hnat 9、usb/host 14 等）；filogic 与 filogic_a73 的 base-files 计数（前者 upgrade 无 keep.d、后者有）亦一致。
- 外围四目录 imagebuilder/sdk/toolchain/llvm-bpf 在旧树中存在，本档案按分档未进内部，无冲突。

**结论**：自 2026-08-22 旧树生成至本档案基准日 2026-08-23，在目录级统计口径下 target/ 未观察到增减变化。此结论仅在该口径内成立（见上文局限）。


## 6. 自我声明节

**覆盖口径**：
- 全展开到叶子并逐文件登记字节数与 mtime 的范围：`target/linux/mediatek/` 全子树（含根层 2 文件；不含 mt7622/、mt7623/、mt7629/ 三历史平台）。
- 本体登记：target 根层直接文件 2 个；`target/linux/Makefile` 1 个。
- 未探索清单（目录占一行、不进内部，本档案对其内部内容不作任何声称）：`target/linux/generic/`（未探索-公共层）、其余 42 个平台目录（未探索-上游平台）、`target/imagebuilder/`、`target/sdk/`、`target/toolchain/`、`target/llvm-bpf/`（未探索-外围骨架）、`mt7622/`、`mt7623/`、`mt7629/`（未探索-历史平台）。

**登记数量（当次人工点数汇总）**：
- 目录节点共 147 个＝target 层 5＋linux 平台层 44＋mediatek 子树 98（＝非历史展开节点 95＋三个历史平台根各占一行 3；历史平台内部未测绘故不计入）。其中未探索占一行的共 50 个＝外围 4＋generic 1＋上游平台 42＋历史平台 3。
- 文件条目共 865 个＝target 根层 2＋linux 层 1＋mediatek 内 862（mediatek 根层 2＋base-files 7＋dts 142＋files 128＋files-6.6 200＋filogic 22＋filogic_a73 28＋image 8＋patches-6.6 325）。
- 大目录计数有辅助交叉核对：patches-6.6 的 325 由人工点数与 `ls -1 … | wc -l` 双路一致确认；mediatek 子树目录数与旧树条目数交叉一致（95 非历史条目逐一比对，见第 5 节）；其余为人工点数。

**数据来源**：全部登记来自 2026-08-23 当次 `ls -l` 输出逐字抄录（基准时刻 17:57:32 CST）；差异对照来自当次 grep 提取的 20260822 旧树三段原文。未使用任何记忆值、文档转述值或旧树照抄值。

**时点声明**：文中 mtime 为仓库文件系统在测绘时刻的属性快照，仅表明时点；此后 target/ 若有任何增删改，本档案即过时，引用前需重验。

**写入过程失误记录（如实登记）**：共两处返工。（1）4.5.2 节 drivers 树首次写入时，rtl8261n 段一行被误写为带勘误注记的错误文本且树在该目录中段截断；发现后当场以正确内容整体替换修复，修复后已重读写入区域确认。（2）本节登记数量初稿将目录节点误算为 170／未探索 49——错误原因是把旧树中历史平台内部的 23 个条目误当作本档案的登记节点（本档案对历史平台只各占一行），且 generic 的归属表述自相矛盾；收尾自查时发现，已修正为目录节点 147／未探索占行 50，第 5 节比对口径同步限定。除此之外无其他返工。

**遗留说明**：无未完成小节；第 4 节各"续写中"状态行均已随对应内容落盘而移除。

