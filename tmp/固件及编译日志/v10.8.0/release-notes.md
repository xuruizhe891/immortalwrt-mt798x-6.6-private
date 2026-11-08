# v10.8.0

| 项 | 值 |
|---|---|
| 固件版本 | v10.8.0 |
| 源码提交 | 38df28a2cd070e290396b14872419a193f758c09 |
| 构建时间 | 2026-11-09T05:35:53+0800 |
| 构建记录 | https://github.com/xuruizhe891/Openwrt-action/actions/runs/42521777391 |
| 运行显示名 | 20261109-v10.8.0 |

## 资产说明

| 资产 | 用途 |
|---|---|
| *squashfs-sysupgrade.itb | 整机刷写用的主固件, 保留配置升级 |
| *initramfs-recovery.itb | 内存运行固件, 用于救砖与不写 flash 的验证 |
| *bl31-uboot.fip / *preloader.bin / *-ram-comb-bl2.bin | bootloader 三段, 只在需要重刷引导时使用 |
| *.manifest / sha256sums / profiles.json | 包清单、校验和、设备描述 |
| mt7988d-tplink-tl-7dr7230-v2.dtb | 本机设备树, 供反编译核对节点 |
| packages.tar.zst | 本轮全部 ipk 包内容, 供定层排查与单独装包 |
| firmware-bundle.tar.zst | 上面这些单文件的整包归档, 便于一次下载全部 |
| build-dir.tar.zst.part* | 编译现场(内核源码、驱动源码、全套 .o/.ko/.o.cmd、staging 与工具链), 分卷 |
| build-info.txt | 补丁应用统计与产物体积 |
| release-notes.md | 本文件 |

## 编译现场分卷还原

```
cat build-dir.tar.zst.part* | zstd -d | tar -xf - -C <目标目录>
```

还原后目录结构为 <目标目录>/build_dir/... 与 <目标目录>/staging_dir/...

## 验收数字(本轮自动统计)

```
# wlan_hwifi 编译入口合并检查(ECR-v10-046)
# 判据: 单包单构建目录, 两个 Kbuild 入口均有产物, symvers 收集完整, modpost 无故障

=== 判据一: build_dir 下的 mtk 包构建目录 ===
mt_hwifi 构建目录:
  无
mt_wifi7 构建目录:
  存在	/home/runner/work/Openwrt-action/Openwrt-action/openwrt/build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73/mt_wifi7
PASS: 只有 mt_wifi7 一个包构建目录

=== 判据二: mt_wifi7 构建树里两个 Kbuild 入口的产物 ===
构建目录: build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73/mt_wifi7
  存在  mt_wifi_ap/mt_wifi.ko  字节=250374952
  存在  wlan_hwifi/mtk_hwifi.ko  字节=7097800
  存在  wlan_hwifi/mtk_pci.ko  字节=1386312
  存在  wlan_hwifi/mtk_wed.ko  字节=583496
  存在  wlan_hwifi/connac_if.ko  字节=611336
  存在  wlan_hwifi/mt7992.ko  字节=628376

=== 判据三: symvers 收集完整度 ===
mt_wifi_ap/Module.symvers 行数 = 38
wlan_hwifi/Module.symvers 行数 = 26
两入口的导出符号去重并集条数 = 64
symvers/mt_wifi7.symvers 行数 = 64
PASS: 收集端行数不少于两入口并集

=== 判据四: modpost 故障信号 ===
undefined! 命中行数 = 0
GPL-incompatible 命中行数 = 0
PASS: modpost 无故障信号

version: v10.8.0
commit: 38df28a2cd070e290396b14872419a193f758c09
run: https://github.com/xuruizhe891/Openwrt-action/actions/runs/42521777391
--- 补丁应用统计(build.log) ---
patch_start: 1510
hunk_offset_or_fuzz_succeeded: 117
hunk_offset: 115
hunk_fuzz: 4
hunk_failed: 0
patch_reversed: 0
--- 构建产物体积 ---
236K	openwrt/bin/targets/mediatek/filogic_a73/mt7988-ram-comb-bl2.bin
252K	openwrt/bin/targets/mediatek/filogic_a73/immortalwrt-v10.8.0-r0-38df28a-mediatek-filogic_a73-tplink_tl-7dr7230-v2-preloader.bin
1.1M	openwrt/bin/targets/mediatek/filogic_a73/immortalwrt-v10.8.0-r0-38df28a-mediatek-filogic_a73-tplink_tl-7dr7230-v2-bl31-uboot.fip
24M	openwrt/bin/targets/mediatek/filogic_a73/immortalwrt-v10.8.0-r0-38df28a-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb
21M	openwrt/bin/targets/mediatek/filogic_a73/immortalwrt-v10.8.0-r0-38df28a-mediatek-filogic_a73-tplink_tl-7dr7230-v2-initramfs-recovery.itb
--- 上游待审(固定 commit 与分支头比对,按 feed 分组) ---
[packages] ahead=23 total_commits=23,涉及包目录 9 个:
  devel/gn mail/msmtp net/apache net/mosquitto net/naiveproxy net/weechat utils/gzip utils/haveged utils/zoneinfo
[luci] ahead=0(与分支头一致)
[routing] ahead=0(与分支头一致)
[telephony] ahead=0(与分支头一致)
```
