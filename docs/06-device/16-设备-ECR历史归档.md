# ECR 历史归档（v4.0 - v7.5）

> 2026-06-17 从 docs/04-工程变更记录.md 拆分。当前活跃 ECR 仍在 docs/04。

---

## v7.4 版本变更记录

### ECR-7.4-001: 根据 v5.3 运行反馈恢复被精简包并启用用户态包源

| 字段 | 内容 |
|------|------|
| **ECR** | 7.4-001 |
| **版本** | v7.4 |
| **日期** | 2026-06-13 |
| **类型** | MOD / ADD |
| **文件** | `.config`<br>`configs/tl-7dr7230-v2.config`<br>`include/version.mk`<br>`files/etc/opkg/distfeeds.conf`<br>`package/base-files/files/etc/uci-defaults/99_disable-distfeeds` |
| **变更原因** | 用户核对 v5.3 实际安装包清单后发现：v7.3 为节省空间移除了 `collectd`、`htop`、`jq`、`luci-app-cpufreq`、`luci-app-statistics`、`f2fs-tools`、`coremark`、`dbus` 等常用包；同时用户要求保留用户态软件源，使用 6.6.93 release 版本 |
| **变更内容** | 1. 在 `.config` 中重新启用上述包；`coremark` 设置为 3 线程<br>2. 生成 `configs/tl-7dr7230-v2.config` 作为 `.config` 的 diffconfig 备份<br>3. `include/version.mk` 与 `.config` 默认版本改为 `v7.4`<br>4. `files/etc/opkg/distfeeds.conf` 改为启用 ImmortalWrt 24.10.2 release 用户态源（base/luci/packages/routing/telephony），kmod 源注释禁用<br>5. `99_disable-distfeeds` 同步写入同样的源配置 |
| **影响分析** | 固件体积增大，剩余空间减少；用户态软件可正常 `opkg update`，但 kmod 仍不能从外部源安装；`collectd` 历史统计功能恢复 |
| **验证状态** | 已验证（v7.4 增量编译成功，manifest 包含新增包） |

### ECR-7.4-002: 版本号升级到 v7.4

| 字段 | 内容 |
|------|------|
| **ECR** | 7.4-002 |
| **版本** | v7.4 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `include/version.mk`<br>`.config` |
| **变更原因** | 按工程规则，配置变更后次版本 +1 |
| **变更内容** | `include/version.mk` 默认版本改为 `v7.4`；`.config` 中 `CONFIG_VERSION_NUMBER="v7.4"` |
| **影响分析** | 固件文件名和 `/etc/openwrt_version` 均显示 v7.4 |
| **验证状态** | 已验证（固件文件名含 `immortalwrt-v7.4-`） |

### ECR-7.4-003: 补充 tc-full/ucode 模块并明确 MTK 闭源 WiFi 下 hostapd-utils 不加

| 字段 | 内容 |
|------|------|
| **ECR** | 7.4-003 |
| **版本** | v7.4+ |
| **日期** | 2026-06-13 |
| **类型** | MOD / ADD |
| **文件** | `.config`<br>`configs/tl-7dr7230-v2.config`<br>`docs/02-工程管理规则.md`<br>`docs/03-当前问题排查.md` |
| **变更原因** | 用户要求继续补回 v5.3 清单中“有没有必要装”的包；同时提醒 MTK 闭源 WiFi 与开源 hostapd/mac80211 控制工具不同，不能按开源经验直接加包 |
| **变更内容** | 1. 加入 `tc-full`（替换 `tc-tiny`）、`kmod-sched-flower`、`ucode-mod-digest`、`ucode-mod-log`、`ucode-mod-uclient`、`uhttpd-mod-lua`<br>2. 审查后决定**不加入 `hostapd-utils`**：MTK 闭源 `mt_wifi7` 使用 `mtwifi-cfg`/`iwpriv`/`atenl` 控制 AP，`hostapd_cli` 对 `ra0`/`rai0` 基本无效<br>3. 在 `docs/02-工程管理规则.md` 新增“MTK 闭源 WiFi 包选择规则” |
| **影响分析** | 增加少量固件体积；避免安装对 MTK 闭源驱动无意义的控制面工具；规则写入文档防止后续 AI/用户误判 |
| **验证状态** | 已验证（v7.4+ 增量编译成功，manifest 包含新增包） |

---

## v7.5 版本变更记录

### ECR-7.5-001: 版本号升级到 v7.5

| 字段 | 内容 |
|------|------|
| **ECR** | 7.5-001 |
| **版本** | v7.5 |
| **日期** | 2026-06-14 |
| **作者/记录者** | rz |
| **类型** | MOD |
| **文件** | `include/version.mk`<br>`.config` |
| **变更原因** | 按工程规则，v7.4 发布后整理文档与管理流程，升级次版本 |
| **变更内容** | `include/version.mk` 默认版本改为 `v7.5`；`.config` 中 `CONFIG_VERSION_NUMBER="v7.5"` |
| **影响分析** | 版本标识递进；v7.5 未单独产出固件 |
| **验证状态** | 已验证（版本号已同步） |

---

## v7.3 版本变更记录

### ECR-7.3-001: 根文件系统默认禁用外部包源（P0-1 加固）

| 字段 | 内容 |
|------|------|
| **ECR** | 7.3-001 |
| **版本** | v7.3 |
| **日期** | 2026-06-13 |
| **类型** | ADD |
| **文件** | `files/etc/opkg/distfeeds.conf`<br>`include/version.mk`<br>`.config` |
| **变更原因** | v6.0 P0-1 已用 `99_disable-distfeeds` 在首次启动后覆盖 `/etc/opkg/distfeeds.conf`，但根文件系统初始仍带 ImmortalWrt 官方 URL；若用户在 uci-defaults 执行前手动 `opkg update` 仍可能触发 ABI 不兼容升级 |
| **变更内容** | 新增 `files/etc/opkg/distfeeds.conf`，通过 OpenWrt overlay 机制直接覆盖 base-files 生成的默认包源文件，内容禁用外部源并说明原因；版本号升级到 v7.3 |
| **影响分析** | 刷机后 `/etc/opkg/distfeeds.conf` 从第一次开机就是禁用状态，`99_disable-distfeeds` 作为第二层保护保留 |
| **验证状态** | 已验证（root.squashfs 中 `/etc/opkg/distfeeds.conf` 为禁用状态） |

### ECR-7.3-002: 版本号升级到 v7.3

| 字段 | 内容 |
|------|------|
| **ECR** | 7.3-002 |
| **版本** | v7.3 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `include/version.mk`<br>`.config` |
| **变更原因** | 按工程规则，代码变更后次版本 +1 |
| **变更内容** | `include/version.mk` 默认版本改为 `v7.3`；`.config` 中 `CONFIG_VERSION_NUMBER="v7.3"` |
| **影响分析** | 固件文件名和 `/etc/openwrt_version` 均显示 v7.3 |
| **验证状态** | 已验证（`/etc/openwrt_release` 显示 `DISTRIB_RELEASE='v7.3'`） |

### ECR-7.3-003: 为 9 个关键文件添加 `rz:` 修改标记头

| 字段 | 内容 |
|------|------|
| **ECR** | 7.3-003 |
| **版本** | v7.3 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js`<br>`package/mtk/drivers/mt_wifi7/files/wifi_e2p.init`<br>`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`<br>`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c`<br>`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`<br>`target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p`<br>`target/linux/mediatek/filogic_a73/base-files/lib/preinit/04_set_netdev_label`<br>`target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` |
| **变更原因** | 工程管理需要：快速识别本地修改文件、生成修改清单、上游同步时保护关键修改 |
| **变更内容** | 在上述 C/H/JS/shell/preinit 文件顶部或修改处附近添加 `rz:` 注释块，注明修改原因、影响、日期、验证状态 |
| **影响分析** | 不影响编译和运行时行为；便于 `grep "rz:"` 生成清单，避免上游同步时遗漏这些修改 |
| **验证状态** | 已验证（v7.3 编译成功，清单可正常生成） |

### ECR-7.3-004: 修正 C 文件 `rz:` 头位置以保留版权声明

| 字段 | 内容 |
|------|------|
| **ECR** | 7.3-004 |
| **版本** | v7.3 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`<br>`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c`<br>`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` |
| **变更原因** | 首次添加 `rz:` 头时放在 GPL/MTK 版权声明之前，可能违反许可证要求并破坏文件头结构 |
| **变更内容** | 将 `rz:` 头移到原有版权声明之后、代码之前；仅调整注释顺序，不改变代码 |
| **影响分析** | 无功能影响；满足许可证要求 |
| **验证状态** | 已验证（增量编译成功） |

### ECR-7.3-005: 新增本地 Git 可视化/辅助工具

| 字段 | 内容 |
|------|------|
| **ECR** | 7.3-005 |
| **版本** | v7.3 |
| **日期** | 2026-06-13 |
| **类型** | ADD |
| **文件** | `tools/git-history-viewer.py`<br>`run-git-gui.sh`<br>`.gitconfig` |
| **变更原因** | 整理历史变更与重构文档需要频繁对比大量 commit；纯命令行效率低，且用户希望有 GUI 方式查看 diff |
| **变更内容** | 1. 新增 `tools/git-history-viewer.py`：基于 PyQt5 的 commit/diff 浏览器，可导出 HTML<br>2. 新增 `run-git-gui.sh`：一键启动 meld + git-gui 环境<br>3. 配置 `.gitconfig` 的 `difftool`/`mergetool` 为 `meld` |
| **影响分析** | 仅开发辅助工具，不进入固件；依赖本地 Python3/PyQt5/meld |
| **验证状态** | 已验证（脚本可运行，meld 可正常 diff） |

---

## v7.2 版本变更记录

### ECR-7.2-001: 5GHz 面板显示无线硬件加速选项

| 字段 | 内容 |
|------|------|
| **ECR** | 7.2-001 |
| **版本** | v7.2 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` |
| **变更原因** | 5GHz 无线高级设置面板不显示“无线硬件加速（Wireless HWNAT）”开关，而 2.4GHz 面板显示；用户误以为 5GHz 没有硬件加速，但实际 WED/WOCPU 卸载工作正常 |
| **变更内容** | 将 `whnat` 选项从仅在 `dbdc_main == '1'` 时显示改为对所有 band 显示；`beacon_int` 仍保留在 `dbdc_main` 分支中 |
| **影响分析** | 5GHz 面板也能看到硬件加速开关，减少误解；底层 WHNAT 仍由 DBDC 主 radio 控制 |
| **验证状态** | 待刷机验证 |

### ECR-7.2-002: MT7988 WOCPU firmware 更新调查（补充）

| 字段 | 内容 |
|------|------|
| **ECR** | 7.2-002 |
| **版本** | v7.2 |
| **日期** | 2026-06-13 |
| **类型** | INFO |
| **文件** | `package/mtk/drivers/*/src/warp_driver/warp/bin/7988_WOCPU*_RAM_CODE_release.bin` |
| **变更原因** | 用户此前提醒检查 MT7988 固件是否有更新；v7.0 仅调查到 2024-05-23 版本 |
| **变更内容** | 进一步检查 `linux-firmware-20241110`，发现其中 `mt7988_wo_0.bin` / `mt7988_wo_1.bin` 版本为 2024-11-10，但文件名、数量（2 个 vs 3 个）、安装路径与闭源 MTK 驱动期望的 `7988_WOCPU{0,1,2}_RAM_CODE_release.bin` 不一致；未直接替换 |
| **影响分析** | v7.2 仍使用闭源驱动内置的 2024-05-23 版本；若后续获得 MTK SDK 对应新固件，可替换后增量编译 |
| **验证状态** | 已调查 |

### ECR-7.2-003: feeds update 检查用户态包版本

| 字段 | 内容 |
|------|------|
| **ECR** | 7.2-003 |
| **版本** | v7.2 |
| **日期** | 2026-06-13 |
| **类型** | INFO |
| **文件** | `feeds.conf.default` |
| **变更原因** | P2-1：用户反馈用户态软件包版本太旧 |
| **变更内容** | 执行 `./scripts/feeds update -a && ./scripts/feeds install -a`；结果所有 feed（packages/luci/routing/telephony）均为最新；`.config` 中版本号与关键配置未丢失 |
| **影响分析** | 当前 feed 已是最新，无可用更新；问题状态更新为“已是最新，待上游发布新版本” |
| **验证状态** | 已验证 |

### ECR-7.2-004: 版本号升级到 v7.2

| 字段 | 内容 |
|------|------|
| **ECR** | 7.2-004 |
| **版本** | v7.2 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `include/version.mk`<br>`.config` |
| **变更原因** | 按工程规则，新增修复后次版本 +1 |
| **变更内容** | `include/version.mk` 默认版本改为 `v7.2`；`.config` 中 `CONFIG_VERSION_NUMBER="v7.2"` |
| **影响分析** | 固件文件名和 `/etc/openwrt_version` 均显示 v7.2 |
| **验证状态** | 已验证（v7.2 全量编译成功，固件文件名含 v7.2） |

---

## v7.1 版本变更记录

### ECR-7.1-001: e2p 提取改为精确 `head -c`，避免文件大小不匹配

| 字段 | 内容 |
|------|------|
| **ECR** | 7.1-001 |
| **版本** | v7.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`<br>`target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p`<br>`package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` |
| **变更原因** | v7.0 用 `dd bs=4096 count=$(( (final_size + 4095) / 4096 ))` 会向上取整读取，导致 e2p 文件实际为 1429504 字节，比 `l1profile` 期望的 1427456 多 2048 字节；MTK 闭源驱动可能因大小不匹配而拒绝加载 e2p |
| **变更内容** | 三处提取逻辑均改为优先使用 `head -c $final_size` 精确读取；保留 `dd bs=4096 \| head -c` 作为兼容备用；`wifi_e2p.init` 非零 offset 时使用 `dd skip + tail + head` |
| **影响分析** | `/lib/firmware/e2p` 严格为 1427456 字节，降低驱动拒绝概率 |
| **验证状态** | 已验证（修改已合并进 v7.2 全量编译） |

### ECR-7.1-002: 修复 hotplug 备用脚本顶层 `local` 关键字

| 字段 | 内容 |
|------|------|
| **ECR** | 7.1-002 |
| **版本** | v7.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |
| **变更原因** | hotplug 脚本被 `/sbin/hotplug-call` 直接 source 执行，顶层作用域使用 `local` 会导致 ash 报错退出，备用机制失效 |
| **变更内容** | 删除顶层 `local final_size`/`local blk`/`local cnt`，改为普通变量赋值 |
| **影响分析** | hotplug 备用脚本可正常执行 |
| **验证状态** | 已验证（代码审查通过；v7.2 全量编译包含） |

### ECR-7.1-003: hotplug 备用脚本同步 patch fallback BIN

| 字段 | 内容 |
|------|------|
| **ECR** | 7.1-003 |
| **版本** | v7.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |
| **变更原因** | 原 hotplug 只 patch e2p，未 patch 三个 fallback BIN；若驱动拒绝 e2p 回退到 BIN，BIN 中仍是默认 MAC |
| **变更内容** | 在 hotplug 脚本中增加对 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`、`MT7992_EEPROM.bin`、`MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` 的 MAC patch |
| **影响分析** | 即使走 hotplug 备用路径，fallback BIN 也有真实 MAC |
| **验证状态** | 已验证（代码审查通过；v7.2 全量编译包含） |

### ECR-7.1-004: preinit e2p hook 缺失 l1profile 时降级使用默认值

| 字段 | 内容 |
|------|------|
| **ECR** | 7.1-004 |
| **版本** | v7.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` |
| **变更原因** | 原脚本在 `/etc/wireless/l1profile.dat` 缺失时直接 abort，但脚本已有安全默认值 |
| **变更内容** | 将默认值提前，缺失 l1profile 时继续用 `e2p`/`0x0`/`0x15c800` 并记录警告；提取完成后记录实际大小与期望值对比 |
| **影响分析** | 提高 preinit hook 在边界情况下的可靠性 |
| **验证状态** | 已验证（代码审查通过；v7.2 全量编译包含） |

### ECR-7.1-005: 版本号升级到 v7.1

| 字段 | 内容 |
|------|------|
| **ECR** | 7.1-005 |
| **版本** | v7.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `include/version.mk`<br>`.config` |
| **变更原因** | 按工程规则，修复后次版本 +1 |
| **变更内容** | `include/version.mk` 默认版本改为 `v7.1`；`.config` 中 `CONFIG_VERSION_NUMBER="v7.1"` |
| **影响分析** | 固件文件名和 `/etc/openwrt_version` 均显示 v7.1 |
| **验证状态** | 已验证（v7.1 未单独产出固件，修改已合并进 v7.2） |

---


## v7.0 版本变更记录

### ECR-7.0-001: 修复 WiFi EEPROM (e2p) 提取失败

| 字段 | 内容 |
|------|------|
| **ECR** | 7.0-001 |
| **版本** | v7.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`<br>`target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |
| **变更原因** | v6.2 刷机后日志仍出现 `Direct firmware load for e2p failed` 和 `RT_CfgSetMacAddress() invalid length (0)`。preinit hook 已运行并成功读取真实 MAC，但 `dd bs=$final_size count=1` 在 busybox dd / mtd 字符设备上分配/读取失败，导致 `/lib/firmware/e2p` 未生成 |
| **变更内容** | 将两处 `dd bs=$final_size count=1` / `dd bs=1425408 count=1` 改为 `bs=4096 count=$(( (final_size + 4095) / 4096 ))`；提取前显式 `mkdir -p /lib/firmware` |
| **影响分析** | e2p 文件可靠生成并 patch 真实 MAC；hotplug 备用机制也能在驱动请求 firmware 时即时补建 |
| **验证状态** | 已验证（v7.2 全量编译包含；用户决定 v7.x 暂不刷机） |

### ECR-7.0-002: root 空密码双重保护

| 字段 | 内容 |
|------|------|
| **ECR** | 7.0-002 |
| **版本** | v7.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `files/etc/shadow`<br>`package/base-files/files/etc/shadow` |
| **变更原因** | 上游提交 `fede527364` 把默认 shadow 改为 admin；当前工作树虽已本地改回空密码，但若工作树改动丢失，固件会退回到 admin |
| **变更内容** | 两个 shadow 文件第一行均设为 `root::0:0:99999:7:::`；board.d 中确认无 `ucidef_set_root_password_plain` |
| **影响分析** | 无论 base-files 默认还是 files overlay，root 都是空密码 |
| **验证状态** | 已编译验证 |

### ECR-7.0-003: 版本号升级到 v7.0

| 字段 | 内容 |
|------|------|
| **ECR** | 7.0-003 |
| **版本** | v7.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `include/version.mk`<br>`.config` |
| **变更原因** | 按工程规则，每次全量编译次版本 +1；v6.2 已迭代多个修正版本，升级到 v7.0 |
| **变更内容** | `include/version.mk` 默认版本改为 `v7.0`；`.config` 中 `CONFIG_VERSION_NUMBER="v7.0"`；`CONFIG_VERSION_FILENAMES=y` 保持不变 |
| **影响分析** | 固件文件名和 `/etc/openwrt_version` 均显示 v7.0 |
| **验证状态** | 已编译验证 |

### ECR-7.0-004: MT7988 WOCPU firmware 更新调查

| 字段 | 内容 |
|------|------|
| **ECR** | 7.0-004 |
| **版本** | v7.0 |
| **日期** | 2026-06-13 |
| **类型** | INFO |
| **文件** | `package/mtk/drivers/*/src/warp_driver/warp/bin/7988_WOCPU*_RAM_CODE_release.bin` |
| **变更原因** | 用户提醒检查 MT7988 固件是否有更新 |
| **变更内容** | 调查上游 origin/HEAD、linux-firmware 20241110、官方 mtk-openwrt-feeds，当前公开渠道均为 2024-05-23 版本；未找到更新的公开二进制 |
| **影响分析** | v7.0 暂不替换；若后续获得 MTK SDK/官方新固件，可替换后增量编译 |
| **验证状态** | 已调查 |

---


## v6.1 版本变更记录

### ECR-6.1-001: 补回 Argon 主题

| 字段 | 内容 |
|------|------|
| **ECR** | 6.1-001 |
| **版本** | v6.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | v6.0 未预装 `luci-theme-argon`，用户恢复备份后主题回退到 Bootstrap |
| **变更内容** | 启用 `CONFIG_PACKAGE_luci-theme-argon=y` 和 `CONFIG_PACKAGE_luci-app-argon-config=y` |
| **影响分析** | 恢复备份后 LuCI 主题正常显示为 Argon |
| **验证状态** | 已验证（manifest 已包含） |

### ECR-6.1-002: 恢复脚本支持保留当前 root 密码

| 字段 | 内容 |
|------|------|
| **ECR** | 6.1-002 |
| **版本** | v6.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `/home/rz/桌面/restore-ImmortalWrt-config.sh` |
| **变更原因** | 脚本直接恢复 `/etc/shadow`，把当前 root 密码改回备份时的旧密码，导致用户无法登录 |
| **变更内容** | 1. 新增 `KEEP_ROOT_PASSWORD=1` 环境变量选项<br>2. 去掉脚本末尾明文打印 WiFi 密码 |
| **影响分析** | 用户可自行选择是否保留当前 root 密码，避免锁死 |
| **验证状态** | 已验证（语法检查通过） |

### ECR-6.1-003: WiFi e2p 备用 hotplug

| 字段 | 内容 |
|------|------|
| **ECR** | 6.1-003 |
| **版本** | v6.1 |
| **日期** | 2026-06-13 |
| **类型** | ADD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |
| **变更原因** | initramfs 中 `85_wifi_e2p` preinit 可能未执行，导致 `/lib/firmware/e2p` 未生成，WiFi 使用默认 BIN |
| **变更内容** | 新增 firmware hotplug 脚本：当驱动请求 `e2p` 时，即时从 factory 提取并 patch 真实 MAC |
| **影响分析** | 即使 preinit 失败，驱动加载时也能得到正确的 e2p |
| **验证状态** | 已编译进 v6.1/v6.2 |

### ECR-6.1-004: 版本号升级到 v6.1

| 字段 | 内容 |
|------|------|
| **ECR** | 6.1-004 |
| **版本** | v6.1 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `include/version.mk`, `.config` |
| **变更原因** | 发布 v6.1 修复版 |
| **变更内容** | `v6.0` → `v6.1` |
| **影响分析** | 版本标识 |
| **验证状态** | 已验证（文件名含 v6.1） |

### ECR-6.1-005: v6.1 实际刷机后发现 e2p MAC patch 仍失败

| 字段 | 内容 |
|------|------|
| **ECR** | 6.1-005 |
| **版本** | v6.1 / v6.2 |
| **日期** | 2026-06-13 |
| **类型** | MOD/ADD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`<br>`target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |
| **变更原因** | v6.1 刷机后 TTL 仍出现 `RT_CfgSetMacAddress() invalid length (0)`；preinit hook 的串口调试输出未出现，无法判断执行路径 |
| **变更内容** | 1. preinit hook 改用 `_log` 同时输出到串口和 `/tmp/preinit-wifi-e2p.log`<br>2. hotplug 脚本增加 `/tmp/mt7992-e2p-hotplug.log` 日志<br>3. 去掉 hotplug 顶层 `local` 关键字，避免 ash 不兼容 |
| **影响分析** | 下次刷机可直接读取日志，定位 e2p 生成与 MAC patch 问题 |
| **验证状态** | 已编译进 v6.2；v7.0/v7.1 继续优化 e2p 提取逻辑 |

### ECR-6.2-001: 将用户备份配置写入固件 overlay

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-001 |
| **版本** | v6.2 |
| **日期** | 2026-06-13 |
| **类型** | ADD |
| **文件** | `files/etc/config/*`, `files/etc/shadow`, `files/etc/crontabs/root`, `files/etc/dnsmasq.conf`, `files/etc/hosts`, `files/etc/rc.local`, `files/etc/uci-defaults/10_disable_services` |
| **变更原因** | 用户运行 `restore-ImmortalWrt-config.sh` 恢复备份后系统崩溃；将配置直接嵌入固件 overlay 可避免运行时覆盖自动生成的文件，从而避免服务冲突 |
| **变更内容** | 1. 将备份中的 UCI 配置（network/wireless/dhcp/firewall/system/luci 等）复制到 `files/etc/config/`<br>2. 设置默认 root 密码为 `admin`<br>3. 保留原备份中的 `dnsmasq.conf`、`crontab`、`hosts`、`rc.local`、`10_disable_services` |
| **影响分析** | 刷机后首次启动即拥有用户配置，无需再执行恢复脚本；`br-lan` 包含 `wan` 为用户的 AP/二层桥接模式 |
| **验证状态** | 已编译进 v6.2（硬编码 overlay 方案后续被 ECR-6.2-008 的 apply-my-config.sh 替代） |

### ECR-6.2-002: 版本号升级到 v6.2

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-002 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `include/version.mk`, `.config` |
| **变更原因** | 发布 v6.2 修复版，包含配置 overlay 与增强 e2p 调试 |
| **变更内容** | `v6.1` → `v6.2`，`CONFIG_VERSION_NUMBER="v6.2"` |
| **影响分析** | 版本标识 |
| **验证状态** | 已验证（文件名含 v6.2） |

### ECR-6.2-003: 更新修改文件清单并说明 AP/二层桥接模式

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-003 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `docs/06-修改文件清单.md` |
| **变更原因** | 用户确认当前为 AP/二层桥接模式，`br-lan` 包含 `wan` 口是 intentional 设计 |
| **变更内容** | 在 `files/etc/config/*` 条目中补充说明 `network` 为 AP/二层桥接模式，`br-lan` 包含 `wan` |
| **影响分析** | 文档与实际网络拓扑一致 |
| **验证状态** | 已更新 |

### ECR-6.2-004: 新增 preinit hook 自动创建 rootfs_data UBI 卷

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-004 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | ADD |
| **文件** | `files/lib/preinit/79_create_rootfs_data` |
| **变更原因** | U-Boot 选项 5 只把 production FIT 写入 `fit` 卷，不创建 `rootfs_data`，导致首次启动没有可写 overlay，root 密码、e2p 等都无法写入 |
| **变更内容** | 在 `80_mount_root` 之前增加 hook，检测 `rootfs_data` 卷是否存在，缺失时调用 `ubimkvol /dev/ubi0 -N rootfs_data -m` 创建。脚本保存为 `files/lib/preinit/79_create_rootfs_data` |
| **影响分析** | U-Boot 选项 5 刷机后可自动获得可写 overlay，配置、e2p、密码均可正常写入 |
| **验证状态** | 已编译进 v6.2 |

**Hook 源码**:
```bash
#!/bin/sh
. /lib/functions.sh
LOG_PREFIX="preinit: create_rootfs_data:"
rootfs_data_exists() {
    for vol in /sys/class/ubi/ubi0_*; do
        [ -e "$vol/name" ] || continue
        [ "$(cat "$vol/name" 2>/dev/null)" = "rootfs_data" ] && return 0
    done
    return 1
}
create_rootfs_data() {
    [ "$INITRAMFS" = "1" ] && return
    [ -d /sys/class/ubi/ubi0 ] || return
    rootfs_data_exists && return
    [ -x /usr/sbin/ubimkvol ] || return
    echo "$LOG_PREFIX rootfs_data volume missing, creating..."
    /usr/sbin/ubimkvol /dev/ubi0 -N rootfs_data -m
}
boot_hook_add preinit_main create_rootfs_data
```

### ECR-6.2-005: root 密码改为空密码

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-005 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `files/etc/shadow`、`target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` |
| **变更原因** | 用户要求空密码，避免密码设置混乱导致无法登录 |
| **变更内容** | 1. `files/etc/shadow` 设为 `root::0:0:99999:7:::`（空密码）<br>2. 删除 board.d 中的 `ucidef_set_root_password_plain "admin"` |
| **影响分析** | 刷机后 root 可直接登录，无需密码 |
| **验证状态** | 已编译进 v6.2（中间迭代，最终空密码方案见 ECR-6.2-010） |

### ECR-6.2-006: 默认禁用 WiFi，避免 MLO 内核 panic

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-006 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `files/etc/config/wireless` |
| **变更原因** | recovery.itb 写入 NAND 启动时触发 `UniEventAllStaUnsolicitHandler` 内核 panic；为优先保证系统能稳定进入可写环境，先禁用 WiFi |
| **变更内容** | 在两个 wifi-device（`MT7992_1_1`、`MT7992_1_2`）中增加 `option disabled '1'` |
| **影响分析** | 首次启动不自动开启 AP，用户可进系统后手动开启；避免启动阶段因闭源 WiFi 驱动问题崩溃 |
| **验证状态** | 已回退，见 ECR-6.2-007 |

### ECR-6.2-007: 回退无线配置与密码到 v5.3 可用状态

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-007 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `files/etc/config/wireless`、`files/etc/shadow`、`target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` |
| **变更原因** | 用户反馈 v5.2/v5.3 无线配置与 admin 密码稳定可用；MLO panic 是 recovery 从 NAND 启动导致，不是 production 无线配置本身问题；空密码和禁用 WiFi 是不必要的改动 |
| **变更内容** | 1. `files/etc/config/wireless` 回退到 v5.3 备份的可用配置（2G `HT40`、去掉 `he_bss_color`/2G `mu_beamformer` 等）<br>2. `files/etc/shadow` 恢复 admin 密码<br>3. board.d 恢复 `ucidef_set_root_password_plain "admin"`<br>4. 保留 `files/lib/preinit/79_create_rootfs_data` |
| **影响分析** | 与 v5.3 一致，仅多一个 rootfs_data 自动创建保护 |
| **验证状态** | 已回退（中间迭代，最终空密码方案见 ECR-6.2-010） |

### ECR-6.2-008: 移除硬编码 overlay 配置，改为独立应用脚本

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-008 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD/DEL |
| **文件** | `files/etc/config/*`、`files/etc/shadow`、`files/etc/dnsmasq.conf`、`files/etc/hosts`、`files/etc/rc.local`、`files/etc/crontabs/*`、`files/etc/uci-defaults/10_disable_services`；新增 `/home/rz/桌面/apply-my-config.sh` |
| **变更原因** | 用户明确要求不要把备份配置硬写入固件，而是写成 UCI/命令脚本 |
| **变更内容** | 1. 删除 `files/etc/` 下所有从备份硬编码的配置文件<br>2. 生成 `/home/rz/桌面/apply-my-config.sh`，通过 `uci import` 逐个导入备份中的 `/etc/config/*`，并复制 dnsmasq.conf、hosts、crontab、rc.local、10_disable_services |
| **影响分析** | 固件恢复为默认配置；用户刷机后只需执行一次脚本即可恢复个人配置 |
| **验证状态** | 脚本已生成，固件已重新编译 |

### ECR-6.2-009: 取消镜像签名，修复网页 sysupgrade 校验失败

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-009 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | 编译命令 |
| **变更原因** | 网页 LuCI sysupgrade 因镜像签名与系统中公钥不匹配而提示校验不通过 |
| **变更内容** | 使用 `make target/install BUILD_KEY=` 重新打包，使 sysupgrade.itb 不带签名，仅保留设备元数据 |
| **影响分析** | 网页升级不再因签名失败；opkg 包签名仍保留 |
| **验证状态** | 已重新编译，镜像尾部无签名块 |

### ECR-6.2-010: root 密码最终设为空密码

| 字段 | 内容 |
|------|------|
| **ECR** | 6.2-010 |
| **版本** | v6.2 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `files/etc/shadow`、`target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` |
| **变更原因** | 用户最终要求不要留密码 |
| **变更内容** | 1. `files/etc/shadow` 第一行为 `root::0:0:99999:7:::`<br>2. 删除 board.d 中 `ucidef_set_root_password_plain "admin"` |
| **影响分析** | 刷机后 root 直接登录，无需密码 |
| **验证状态** | 已编译进 v6.2 |

---


## v6.0 版本变更记录（待编译）

### ECR-6.0-001: WiFi 固件更新为 BE7200-20260310

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-001 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | 默认 `mt_hwifi` 使用 `PKG_BUILD_DIR` 内置固件，版本较旧；`package/mtk/drivers/mt_hwifi/files/BE7200-20260310/` 提供了更新的 MT7992 固件 |
| **变更内容** | 启用 BE7200 自定义固件并选择最新版本：<br>1. `CONFIG_MTK_HWIFI_FW_BE7200=y`<br>2. `CONFIG_MTK_HWIFI_FW_BE7200_20260310=y`<br>3. `CONFIG_MTK_HWIFI_FW_PATH_BE7200="BE7200-20260310"` |
| **影响分析** | 使用 files/ 下 2026-03-10 版本固件，可能修复 WiFi 稳定性/性能问题 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-002: 调整 rootfs 分区并精简包

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-002 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | NAND 总共 128MB，旧配置 rootfs 分区偏小且包含冗余包，导致剩余空间不足 |
| **变更内容** | 1. `CONFIG_TARGET_ROOTFS_PARTSIZE=104`<br>2. **移除 D-Bus 相关**：`dbus`、`dbus-utils`、`libdbus`<br>3. **移除 USB 主机控制器与外设驱动**（保留 `automount`/`block-mount` 所需的最小 USB 存储栈）：<br>   - 主机控制器：`kmod-usb3`、`kmod-usb2`、`kmod-usb2-pci`、`kmod-usb-ohci`、`kmod-usb-ohci-pci`、`kmod-usb-ehci`、`kmod-usb-uhci`、`kmod-usb-dwc2`、`kmod-usb-dwc2-pci`、`kmod-usb-dwc3`<br>   - HID 与人机交互：`kmod-usb-hid`、`kmod-usb-hid-cp2112`、`kmod-usb-hid-mcp2221`<br>   - USB 转串口：`kmod-usb-serial` 及所有子驱动（ftdi、pl2303、cp210x、ch341、option 等）<br>   - USB 网卡：`kmod-usb-net` 及所有子驱动（rtl8152、ax88179、cdc-ether、rndis、qmi-wwan 等）<br>   - USB 音频/LED/ATM：`kmod-usb-acm`、`kmod-usb-cm109`、`kmod-usb-ledtrig-usbport`、`kmod-usb-atm`<br>   - **保留**：`kmod-usb-core`、`kmod-usb-storage`、`kmod-usb-storage-extras`、`kmod-usb-storage-uas`、`kmod-scsi-core`（`automount` 依赖）<br>4. **精简文件系统模块**（保留 USB 存储常用格式）：<br>   - **保留**：`kmod-fs-vfat`、`kmod-fs-exfat`、`kmod-fs-ntfs3`、`kmod-fs-ext4`（`automount` 依赖）、`kmod-fs-btrfs`（`luci-app-turboacc-mtk` 依赖）<br>   - **移除**：`kmod-fs-f2fs`、`kmod-fs-cifs`、`kmod-fs-nfs`/`nfsd`、`kmod-fs-ksmbd`、`kmod-fs-xfs`、`kmod-fs-udf`、`kmod-fs-hfs`/`hfsplus`、`kmod-fs-jfs`、`kmod-fs-reiserfs`、`kmod-fs-isofs`、`kmod-fs-squashfs`、`kmod-fs-cramfs`、`kmod-fs-minix`、`kmod-fs-msdos`、`kmod-fs-9p`、`kmod-fs-afs`、`kmod-fs-autofs4`、`kmod-fs-configfs`、`kmod-fs-exportfs`、`kmod-fs-fscache`、`kmod-fs-netfs`<br>5. **网络虚拟化/容器/特殊驱动**：<br>   - **移除**：`kmod-sfp`、`kmod-xdp-sockets-diag`、`kmod-tun`、`docker`、`dockerd`、`docker-compose`、`podman`、`lxc`<br>   - **保留但不可移除**：`kmod-veth`、`kmod-bonding`、`kmod-wireguard`（`luci-app-turboacc-mtk` 依赖）；`kmod-macvlan`（`shellsync` 依赖）<br>6. **移除其他 SoC / 无线网卡 firmware**：<br>   - `trusted-firmware-a-mt7981-ram-*`（MT7981 SoC，本机为 MT7988）<br>   - `trusted-firmware-a-mt7986-ram-*`（MT7986 SoC，本机为 MT7988）<br>   - `kmod-phy-aquantia`、`kmod-phy-airoha-*`（AN8855/EN8801SC/EN8811H，0613 上游已移除）<br>   - `ath11k-firmware-*`、`ath12k-firmware-*`、`iwlwifi-firmware-*` 等 x86/Qualcomm 无线固件 |
| **影响分析** | 释放存储空间，匹配 NAND 实际容量 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-003: 预装用户常用工具包

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-003 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | 避免刷机后从外部源安装包导致 ABI 不兼容 |
| **变更内容** | 新增预装：`debugfs`, `iperf3`, `iw-full`, `luci-app-upnp`, `miniupnpd-nftables`, `nano-plus`, `tcpdump`, `ethtool-full`, `rpcd-mod-rpcsys`, `libpcap`, `kmod-crypto-{ccm,cmac,ctr,gcm,geniv,gf128,ghash,seqiv}` |
| **影响分析** | 常用工具内置，减少用户从外部源安装需求 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-004: 同步 0613 上游更新

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-004 |
| **版本** | v6.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD/SYNC |
| **文件** | `target/linux/mediatek/filogic_a73/target.mk`, `target/linux/mediatek/filogic_a73/config-6.6`, `target/linux/mediatek/filogic/base-files/etc/board.d/01_leds` |
| **变更原因** | 0613 上游仓库有更新，需要同步到本地修改 |
| **变更内容** | 合并上游 0613 变更，保留本地 `-rz` 修改（`VERSION_SUBTARGET:=filogic`、`CONFIG_MTD_SPI_NAND_DOSILICON=y`、v1/v2 LED 配置） |
| **影响分析** | 获得上游最新修复，同时保持 TL-7DR7230 v2 适配 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-005: 版本号 v6.0

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-005 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `include/version.mk`, `.config` |
| **变更原因** | 标识 v6.0 版本 |
| **变更内容** | `v5.2` → `v6.0`，`CONFIG_VERSION_NUMBER="v6.0"` |
| **影响分析** | 版本标识 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-006: 保留 `luci-app-turboacc-mtk`

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-006 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD（保留） |
| **文件** | `.config` |
| **变更原因** | 曾考虑移除 `luci-app-turboacc-mtk` 以避免 `kmod-ipt-fullconenat` 依赖，但用户指出该应用控制 MTK 硬件加速和 WiFi 数据卸载 |
| **变更内容** | 保留 `CONFIG_PACKAGE_luci-app-turboacc-mtk=y` 和 `CONFIG_PACKAGE_luci-i18n-turboacc-mtk-zh-cn=y` |
| **影响分析** | `kmod-ipt-fullconenat` 作为依赖仍会安装，但这是 MTK 硬件加速控制面必需的 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-007: 修正目标设备选择

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-007 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | `.config` 中目标设备误选为 `arcadyan_mozart`，未选中 TL-7DR7230 v2，直接编译会产生错误设备固件 |
| **变更内容** | 1. 取消 `CONFIG_TARGET_mediatek_filogic_a73_DEVICE_arcadyan_mozart=y`<br>2. 启用 `CONFIG_TARGET_mediatek_filogic_a73_DEVICE_tplink_tl-7dr7230-v2=y` |
| **影响分析** | 确保编译产物为 TL-7DR7230 v2 专用固件 |
| **验证状态** | 已验证（defconfig 通过） |

### ECR-6.0-008: 禁用外部 distfeeds.conf

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-008 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | ADD |
| **文件** | `package/base-files/files/etc/uci-defaults/99_disable-distfeeds` |
| **变更原因** | 用户混用 ImmortalWrt 官方包源导致 ubus/libucode ABI 崩溃、netifd 异常 |
| **变更内容** | 新增 uci-defaults 脚本，首次启动后覆盖 `/etc/opkg/distfeeds.conf` 为禁用外部源说明 |
| **影响分析** | 阻止用户通过官方源升级不兼容包，但可通过同一次编译的 `packages/` 目录手动安装 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-009: 修复首页 CPU MHz 显示

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-009 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `package/emortal/autocore/files/generic/cpuinfo` |
| **变更原因** | `cpuinfo` 脚本未对 `mediatek` 目标读取 cpufreq，导致 LuCI 首页 CPU 频率为空 |
| **变更内容** | 在 `mediatek`/* 分支中增加读取 `/sys/devices/system/cpu/cpufreq/policy0/cpuinfo_cur_freq` 并格式化显示为 MHz |
| **影响分析** | 修复首页 CPU 频率显示 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-010: WPA3/OWE 支持确认

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-010 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD/CONF |
| **文件** | `.config`, `package/mtk/drivers/mt_wifi7/Makefile`, `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` |
| **变更原因** | 用户反馈 WiFi 加密选项缺少 `WPA2-PSK/WPA3-SAE Mixed Mode`；`wireless-mtk.js` 的 `mtwifi` 分支只提供 `sae`/`psk2`，没有 `sae-mixed` |
| **变更内容** | 1. `.config` 启用 `CONFIG_PACKAGE_wpad-openssl=y`<br>2. `.config` 启用 `CONFIG_MTK_WIFI7_WPA3_SUPPORT=y`<br>3. `mt_wifi7` Makefile 已启用 `WPA3_SUPPORT`/`OWE_SUPPORT`<br>4. 修改 LuCI `wireless-mtk.js`，在 `hwtype == 'mtwifi'` 且 `ifmode == 'ap'` 分支中新增 `sae-mixed` 选项 |
| **影响分析** | WPA2/WPA3 混合模式应在 LuCI 中可见并可用 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-011: 补全预装用户工具包

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-011 |
| **版本** | v6.0 |
| **日期** | 2026-06-14 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | `make defconfig` 后发现 `iperf3`、`nano-plus`、`luci-app-upnp`、`miniupnpd-nftables` 未实际启用 |
| **变更内容** | 显式启用：<br>1. `CONFIG_PACKAGE_iperf3=y`<br>2. `CONFIG_PACKAGE_nano-plus=y`<br>3. `CONFIG_PACKAGE_luci-app-upnp=y`<br>4. `CONFIG_PACKAGE_miniupnpd-nftables=y` |
| **影响分析** | 确保用户所需工具预装到固件中，避免刷机后从外部源安装 |
| **验证状态** | 已验证（defconfig 通过） |

### ECR-6.0-012: 修复 dosilicon SPI-NAND patch 的 Makefile hunk

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-012 |
| **版本** | v6.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/patches-6.6/340-mtd-spinand-Support-dosilicon.patch` |
| **变更原因** | V4/v5.x 在旧仓库时该 patch 已正常工作；**0613 上游同步后**，`drivers/mtd/nand/spi/Makefile` 中新增了 `fidelix.o`，补丁仍按旧行（无 `fidelix.o`）匹配，导致全量编译时 Makefile hunk 失败 |
| **变更内容** | 更新 Makefile hunk，使 `dosilicon.o` 按字母顺序插入到 `fidelix.o` 之前：<br>旧：`spinand-objs := core.o alliancememory.o ato.o esmt.o etron.o fidelix.o foresee.o gigadevice.o`<br>新：`spinand-objs := core.o alliancememory.o ato.o esmt.o etron.o dosilicon.o fidelix.o foresee.o gigadevice.o` |
| **影响分析** | 修复 0613 上游同步导致的 patch 上下文回归，保留 Dosilicon SPI-NAND 支持 |
| **验证状态** | 已验证（v6.0 全量编译成功并刷机） |

### ECR-6.0-013: 工程文档重命名并统一命名方式

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-013 |
| **版本** | v6.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD/ORG |
| **文件** | `docs/*.md` 全部 |
| **变更原因** | 工程文档文件名均为英文，不便于识别内容，阅读顺序也不清晰 |
| **变更内容** | 1. 所有 `docs/*.md` 主文档按阅读顺序重命名为 `序号-原名-中文说明.md`<br>2. 同步更新文档内部所有交叉链接<br>3. `docs/archive/99-完整工程记忆.md` 改为由重命名后的主文档重新生成 |
| **影响分析** | 文档导航更直观，阅读顺序由文件名序号体现；单文件底稿继续保留 |
| **验证状态** | 已验证（链接已批量替换） |

### ECR-6.0-014: 修复 `iw-full` 与 `iw` 包冲突

| 字段 | 内容 |
|------|------|
| **ECR** | 6.0-014 |
| **版本** | v6.0 |
| **日期** | 2026-06-13 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | 全量编译到 `package/install` 阶段报错：`Package iw-full wants to install file /usr/sbin/iw, but that file is already provided by package iw` |
| **变更内容** | 取消默认 `iw` 包，保留 `iw-full`：<br>`# CONFIG_PACKAGE_iw is not set`<br>`CONFIG_PACKAGE_iw-full=y` |
| **影响分析** | 消除包冲突，确保 `iw-full` 能正常安装 |
| **验证状态** | 已验证（`iw-full` 出现在 manifest 中，编译成功） |

---


## v5.2 版本变更记录（待编译）

### ECR-v5.2-001: warp_woctrl 日志级别优化

| 字段 | 内容 |
|------|------|
| **ECR** | v5.2-001 |
| **版本** | v5.2 |
| **日期** | 2026-06-07 |
| **类型** | MOD |
| **文件** | `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` |
| **变更原因** | `warp_woctrl_reset_wocpu(): can't get reset control, rst_warp=-517` 在日志中出现6次，但这是无害的调试信息（`warp_wo_reset()` 通过寄存器直接复位WOCPU，不依赖reset control）。`WARP_DBG_OFF` 级别导致该日志始终打印，产生大量重复输出。 |
| **变更内容** | 将 `WARP_DBG_OFF` 改为 `WARP_DBG_INF`，降低日志级别 |
| **影响分析** | 减少无关日志输出，不影响WOCPU复位功能 |
| **验证状态** | 已编译进 v5.2 |

**Diff**:
```diff
 	if (IS_ERR(rst_warp)) {
-		warp_dbg(WARP_DBG_OFF, "%s(): can't get reset control, rst_warp=%ld\n",
+		warp_dbg(WARP_DBG_INF, "%s(): can't get reset control, rst_warp=%ld (using register reset instead)\n",
 			__func__, PTR_ERR(rst_warp));
 		return WARP_FAIL_STATUS;
 	}
```

### ECR-v5.2-002: 版本号 v5.2

| 字段 | 内容 |
|------|------|
| **ECR** | v5.2-002 |
| **版本** | v5.2 |
| **日期** | 2026-06-07 |
| **类型** | MOD |
| **文件** | `include/version.mk`, `.config` |
| **变更原因** | 标识v5.2版本 |
| **变更内容** | `v5.1` → `v5.2` |
| **影响分析** | 版本标识 |
| **验证状态** | 已验证（文件名含 v5.2） |

---


## v5.1 版本变更记录

### ECR-v5.1-001: 包源 404 修复 (filogic_a73 → filogic)

| 字段 | 内容 |
|------|------|
| **ECR** | v5.1-001 |
| **版本** | v5.1 |
| **日期** | 2026-06-07 |
| **类型** | MOD |
| **文件** | `include/version.mk`, `target/linux/mediatek/filogic_a73/target.mk` |
| **变更原因** | `SUBTARGET:=filogic_a73` 导致 `distfeeds.conf` 中 targets 包 URL 为 `mediatek/filogic_a73`，但 ImmortalWrt 官方包源只有 `mediatek/filogic`，返回 404 |
| **变更内容** | 1. `target.mk` 增加 `VERSION_SUBTARGET:=filogic`<br>2. `version.mk` 中 `%S` 替换逻辑改为优先使用 `VERSION_SUBTARGET` |
| **影响分析** | opkg update 不再 404，但**不要混用 OpenWrt 官方包源**（ABI不兼容） |
| **验证状态** | 已验证 |

**Diff - version.mk**:
```diff
-VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),24.10-SNAPSHOT)
+VERSION_NUMBER:=$(if $(VERSION_NUMBER),$(VERSION_NUMBER),v5.1)

-	-e 's,%S,$(call sed_escape,$(BOARD)/$(SUBTARGET)),g' \
+	-e 's,%S,$(call sed_escape,$(if $(VERSION_SUBTARGET),$(BOARD)/$(VERSION_SUBTARGET),$(BOARD)/$(SUBTARGET))),g' \
```

**Diff - target.mk**:
```diff
 ARCH:=aarch64
 SUBTARGET:=filogic_a73
+VERSION_SUBTARGET:=filogic
 BOARDNAME:=Filogic 8x0 (MT798x - A73)
```

### ECR-v5.1-002: WiFi e2p 时序修复

| 字段 | 内容 |
|------|------|
| **ECR** | v5.1-002 |
| **版本** | v5.1 |
| **日期** | 2026-06-07 |
| **类型** | ADD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` |
| **变更原因** | `wifi_e2p.init` (START=07) 在 procd boot runlevel 执行，但 `mt7992` 驱动在 coldplug/preinit 阶段就已加载，导致 e2p 文件在驱动加载后才生成 |
| **变更内容** | 新增 preinit 脚本，在 `preinit_main` hook 中执行（编号 85 > 80_mount_root），提前准备 e2p 并 patch MAC |
| **影响分析** | 解决核心时序问题，驱动加载时 e2p 已存在 |
| **验证状态** | 待刷机验证 |

### ECR-v5.1-003: SKU 硬编码 BE7200

| 字段 | 内容 |
|------|------|
| **ECR** | v5.1-003 |
| **版本** | v5.1 |
| **日期** | 2026-06-07 |
| **类型** | MOD |
| **文件** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` |
| **变更原因** | `mt7992_get_sku_decision()` 读取 strap 寄存器不稳定，t=10s 时得到 BE6500，t=21s 时得到 BE7200，导致射频配置可能错误 |
| **变更内容** | 强制返回 `MT7992_SKU_BE7200_MT7975_MT7979`，跳过 strap 寄存器读取 |
| **影响分析** | 消除 SKU 双值现象，确保始终使用正确的 BE7200 配置 |
| **验证状态** | 已验证（字符串在 ko 中确认） |

**Diff**:
```diff
 static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
 {
-	UINT32 sku_type = MT7992_SKU_INVALID;
-	UINT32 adie_num = MT7992_ADIE_MULTI;
-	UINT32 adie_type = 0;
-	UINT32 chip_id = 0;
-	UINT16 value = 0;
-
-	RTMP_IO_READ32(ad->hdev_ctrl, MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR, &adie_num);
-	... (大量寄存器读取逻辑)
+	UINT32 sku_type = MT7992_SKU_BE7200_MT7975_MT7979;
+	MTWF_PRINT("\033[1;33mSKU: #%d.MT7992-BE7200-7975-7979 (forced for TL-7DR7230)\033[0m\n",
+		sku_type);
+	return sku_type;
 }
```

### ECR-v5.1-004: 固件文件名包含版本号

| 字段 | 内容 |
|------|------|
| **ECR** | v5.1-004 |
| **版本** | v5.1 |
| **日期** | 2026-06-07 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | 生成的固件文件名不包含版本号，难以区分 |
| **变更内容** | 增加 `CONFIG_VERSION_FILENAMES=y` |
| **影响分析** | 固件文件名变为 `immortalwrt-v5.1-mediatek-filogic_a73-...` |
| **验证状态** | 已验证 |

---


## V5 版本变更记录

### ECR-V5-001: WiFi EEPROM/MAC 随机地址修复

| 字段 | 内容 |
|------|------|
| **ECR** | V5-001 |
| **版本** | V5 |
| **日期** | 2026-06-06 |
| **类型** | MOD |
| **文件** | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` |
| **变更原因** | 闭源 `mt_wifi7` 驱动加载 `/lib/firmware/e2p` 失败，fallback 到默认 BIN，BIN 中 MAC 为 MTK 默认值，导致 WiFi 使用随机 MAC |
| **变更内容** | 在 `check_e2p()` 中增加：<br>1. 从 factory `0x1e001c` 读取真实 MAC (`mtd_get_mac_binary`)<br>2. 计算 band1 MAC (`macaddr_add $real_mac 1`)<br>3. 用 `dd` 将真实 MAC 写入 e2p 文件偏移 0x04 (band0) 和 0x0a (band1)<br>4. **同时** patch 3 个 fallback BIN 文件：`MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`、`MT7992_EEPROM.bin`、`MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` |
| **影响分析** | WiFi MAC 恢复为设备真实 MAC，但驱动仍可能拒绝 e2p 文件（时序问题未解决） |
| **验证状态** | 部分解决，时序问题待v5.1修复 |

**Diff**:
```diff
@@ -79,6 +79,37 @@
 		;;
 	esac

+	# Fixup real MAC for TP-Link TL-7DR series
+	# TL-7DR stores real MAC at factory 0x1e001c instead of standard EEPROM 0x04
+	# IMPORTANT: MTK closed-source driver may reject the e2p file with
+	# "The EEPROM in Flash is wrong, use default" and fall back to default BIN.
+	# We must also patch the default BIN files to ensure correct MAC.
+	if [ -f "$FW" ]; then
+		. /lib/functions/system.sh
+		local real_mac=$(mtd_get_mac_binary factory 0x1e001c)
+		if [ -n "$real_mac" ] && [ "$real_mac" != "00:00:00:00:00:00" ]; then
+			local band1_mac=$(macaddr_add "$real_mac" 1)
+			local mac_hex=$(echo "$real_mac" | sed 's/://g')
+			local band1_hex=$(echo "$band1_mac" | sed 's/://g')
+
+			# Overwrite band0 MAC at e2p offset 0x04
+			printf "$mac_hex" | dd of="$FW" bs=1 seek=4 count=6 conv=notrunc 2>/dev/null
+			# Overwrite band1 MAC at e2p offset 0x0a
+			printf "$band1_hex" | dd of="$FW" bs=1 seek=10 count=6 conv=notrunc 2>/dev/null
+
+			# Also patch default fallback BIN files in case driver rejects e2p
+			for bin in /lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin \
+					/lib/firmware/MT7992_EEPROM.bin \
+					/lib/firmware/MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin; do
+				if [ -f "$bin" ]; then
+					printf "$mac_hex" | dd of="$bin" bs=1 seek=4 count=6 conv=notrunc 2>/dev/null
+					printf "$band1_hex" | dd of="$bin" bs=1 seek=10 count=6 conv=notrunc 2>/dev/null
+				fi
+			done
+		fi
+	fi
+
 	rm -f /tmp/l1profile.sh
 }
```

### ECR-V5-002: 禁用第二 WiFi 卡

| 字段 | 内容 |
|------|------|
| **ECR** | V5-002 |
| **版本** | V5 |
| **日期** | 2026-06-06 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | TL-7DR7230 v2 只有一张 MT7992 无线卡，驱动尝试初始化不存在的 second_card 导致错误 |
| **变更内容** | 注释掉 `CONFIG_second_card=y` 和 `CONFIG_second_card_name="MT7992"` |
| **影响分析** | 消除 second_card 初始化错误 |
| **验证状态** | 已验证 |

### ECR-V5-003: 版本号 V5

| 字段 | 内容 |
|------|------|
| **ECR** | V5-003 |
| **版本** | V5 |
| **日期** | 2026-06-06 |
| **类型** | MOD |
| **文件** | `include/version.mk`, `.config` |
| **变更原因** | 标识V5版本 |
| **变更内容** | `VERSION_NUMBER` 默认值改为 `V5`；`.config` 增加 `CONFIG_VERSION_NUMBER="V5"` |
| **影响分析** | 版本标识 |
| **验证状态** | 已验证 |

### ECR-V5-004: root 空密码

| 字段 | 内容 |
|------|------|
| **ECR** | V5-004 |
| **版本** | V5 |
| **日期** | 2026-06-06 |
| **类型** | MOD |
| **文件** | `package/base-files/files/etc/shadow` |
| **变更原因** | 刷机后无需密码直接登录，便于调试 |
| **变更内容** | `root:$5$...` → `root::0:0:99999:7:::` |
| **影响分析** | 安全风险（仅用于调试阶段） |
| **验证状态** | 已验证 |

### ECR-V5-005: 包源更新

| 字段 | 内容 |
|------|------|
| **ECR** | V5-005 |
| **版本** | V5 |
| **日期** | 2026-06-06 |
| **类型** | MOD |
| **文件** | `include/version.mk` |
| **变更原因** | 更新包源为 ImmortalWrt 24.10-SNAPSHOT |
| **变更内容** | `VERSION_REPO` 更新为 `https://downloads.immortalwrt.org/releases/24.10-SNAPSHOT` |
| **影响分析** | opkg 包源指向正确版本 |
| **验证状态** | 已验证 |

---


## V4 版本变更记录

### ECR-V4-001: mt7988d thermal cooling-maps 编译错误

| 字段 | 内容 |
|------|------|
| **ECR** | V4-001 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` |
| **变更原因** | `mt7988d-tplink-tl-7dr-common.dtsi` 中 `/delete-node/ cpu@3` 移除了 `cpu3`，但 `&cpu_thermal` 的 `cooling-maps` 仍引用 `&cpu3`，导致设备树编译错误 |
| **变更内容** | 覆盖 `&cpu_thermal` 的 `cooling-maps`，将 `cpu-active-hot` 的 `cooling-device` 仅保留 `&cpu0`、`&cpu1`、`&cpu2`，删除对 `&cpu3` 的引用 |
| **影响分析** | 修复编译错误，不影响thermal功能（MT7988D只有3核） |
| **验证状态** | 已验证 |

### ECR-V4-002: HNAT PPD NULL 指针 panic

| 字段 | 内容 |
|------|------|
| **ECR** | V4-002 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` |
| **变更原因** | HNAT初始化时 `br-lan` 尚未建立，`ppd_dev_setting()` 中 `g_ppdev` 或 `ppd_dev` 为 NULL，导致空指针解引用 panic |
| **变更内容** | 1. `ppd_dev_setting()` 末尾增加 NULL 检查，仅在非 NULL 时打印设备名<br>2. `do_hnat_mape_w2l_fast()` 中增加 `g_ppdev` 为 NULL 时的提前返回（`-1`），避免将 NULL 赋值给 `skb->dev` |
| **影响分析** | 防止HNAT在网络未就绪时panic，不影响正常HNAT功能 |
| **验证状态** | 已验证 |

### ECR-V4-003: wpad-openssl 缺失

| 字段 | 内容 |
|------|------|
| **ECR** | V4-003 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `.config` |
| **变更原因** | 固件缺少 `wpad-openssl` 包，导致WiFi无法启用WPA2/WPA3加密 |
| **变更内容** | 增加 `CONFIG_PACKAGE_wpad-openssl=y` |
| **影响分析** | WiFi加密功能恢复正常 |
| **验证状态** | 已验证 |

### ECR-V4-004: filogic 子目标 LED pattern 续行符错误

| 字段 | 内容 |
|------|------|
| **ECR** | V4-004 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic/base-files/etc/board.d/01_leds` |
| **变更原因** | `tplink,tl-7dr7230-v1|` 后缺少 `\` 续行符，导致shell语法错误 |
| **变更内容** | 补全 `\` 续行符 |
| **影响分析** | LED初始化脚本正常执行 |
| **验证状态** | 已验证 |

### ECR-V4-005: filogic 子目标网络配置错误

| 字段 | 内容 |
|------|------|
| **ECR** | V4-005 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic/base-files/etc/board.d/02_network` |
| **变更原因** | v1/v2 的错误 case 调用了 `ucidef_set_interfaces_lan_wan`，破坏了网络接口配置；`mercusys,mr90x-v1` 与 `tplink,re6000xd` 的 case 关联断裂 |
| **变更内容** | 1. 删除 v1/v2 的错误 case<br>2. 恢复 `mercusys,mr90x-v1|\` 与 `tplink,re6000xd)` 的关联<br>3. `wan` 加引号改为 `"wan"` |
| **影响分析** | 网络接口配置正确，LAN/WAN 分离正常 |
| **验证状态** | 已验证 |

### ECR-V4-006: dosilicon SPI-NAND 支持

| 字段 | 内容 |
|------|------|
| **ECR** | V4-006 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | ADD/DEL |
| **文件** | 新增 `target/linux/mediatek/patches-6.6/340-mtd-spinand-Support-dosilicon.patch`<br>删除 `target/linux/mediatek/patches-6.6/340-mtd-spinand-Add-support-for-the-Fidelix-FM35X1GA.patch` |
| **变更原因** | TL-7DR7230 v2 使用 dosilicon SPI-NAND 闪存，原 Fidelix patch 不支持 |
| **变更内容** | 用 dosilicon SPI-NAND 支持 patch 替代原 Fidelix patch |
| **影响分析** | 闪存识别和读写正常 |
| **验证状态** | 已验证 |

### ECR-V4-007: 版本号 V4

| 字段 | 内容 |
|------|------|
| **ECR** | V4-007 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `include/version.mk` |
| **变更原因** | 标识初始闭源固件版本 |
| **变更内容** | `VERSION_NUMBER` 默认值改为 `V4` |
| **影响分析** | 版本标识 |
| **验证状态** | 已验证 |

### ECR-V4-008: root 密码 admin

| 字段 | 内容 |
|------|------|
| **ECR** | V4-008 |
| **版本** | V4 |
| **日期** | 2026-06-01 |
| **类型** | MOD |
| **文件** | `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` |
| **变更原因** | 刷机后需要默认密码登录 |
| **变更内容** | 增加 `ucidef_set_root_password_plain "admin"` |
| **影响分析** | root密码设为admin |
| **验证状态** | 已验证 |

---


## 完整修改文件清单（按版本）

### V4
1. `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` (MOD)
2. `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` (MOD)
3. `.config` (MOD)
4. `target/linux/mediatek/filogic/base-files/etc/board.d/01_leds` (MOD)
5. `target/linux/mediatek/filogic/base-files/etc/board.d/02_network` (MOD)
6. `target/linux/mediatek/patches-6.6/340-mtd-spinand-Support-dosilicon.patch` (ADD)
7. `target/linux/mediatek/patches-6.6/340-mtd-spinand-Add-support-for-the-Fidelix-FM35X1GA.patch` (DEL)
8. `include/version.mk` (MOD)
9. `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` (MOD)

### V5
1. `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` (MOD)
2. `.config` (MOD)
3. `include/version.mk` (MOD)
4. `package/base-files/files/etc/shadow` (MOD)

### v5.1
1. `include/version.mk` (MOD)
2. `target/linux/mediatek/filogic_a73/target.mk` (MOD)
3. `package/base-files/files/etc/shadow` (MOD)
4. `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` (MOD)
5. `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` (ADD)
6. `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` (MOD)
7. `.config` (MOD)

### v5.2
1. `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` (MOD)
2. `include/version.mk` (MOD)
3. `.config` (MOD)

### v6.0
1. `.config` (MOD)
2. `include/version.mk` (MOD)
3. `target/linux/mediatek/filogic_a73/target.mk` (MOD/SYNC)
4. `target/linux/mediatek/filogic_a73/config-6.6` (MOD/SYNC)
5. `target/linux/mediatek/filogic/base-files/etc/board.d/01_leds` (MOD/SYNC)
6. `package/base-files/files/etc/uci-defaults/99_disable-distfeeds` (ADD)
7. `package/emortal/autocore/files/generic/cpuinfo` (MOD)
8. `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` (MOD)
9. `target/linux/mediatek/patches-6.6/340-mtd-spinand-Support-dosilicon.patch` (MOD)
10. `docs/*.md` (MOD/ORG)
11. `.config` (MOD)

### v6.1
1. `.config` (MOD) — 补回 Argon 主题
2. `/home/rz/桌面/restore-ImmortalWrt-config.sh` → `/home/rz/桌面/apply-my-config.sh` (MOD/NEW) — 恢复脚本改进
3. `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` (ADD) — e2p 备用 hotplug
4. `include/version.mk`, `.config` (MOD) — 版本号 v6.1

### v6.2
1. `files/etc/config/*`, `files/etc/shadow`, `files/etc/crontabs/root`, `files/etc/dnsmasq.conf`, `files/etc/hosts`, `files/etc/rc.local`, `files/etc/uci-defaults/10_disable_services` (ADD) — 将备份配置写入固件 overlay（后续已回退）
2. `files/lib/preinit/79_create_rootfs_data` (ADD) — 自动创建 `rootfs_data` UBI 卷
3. `files/etc/shadow`, `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` (MOD) — root 空密码最终方案
4. `include/version.mk`, `.config` (MOD) — 版本号 v6.2

### v7.0
1. `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` (MOD) — 修复 `dd bs` 过大
2. `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` (MOD) — 同步修复 `dd bs`
3. `files/etc/shadow`, `package/base-files/files/etc/shadow` (MOD) — root 空密码双重保护
4. `include/version.mk`, `.config` (MOD) — 版本号 v7.0

### v7.1
1. `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` (MOD) — e2p 精确 `head -c` 提取
2. `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` (MOD) — 移除顶层 `local`、精确 `head -c`、patch fallback BIN
3. `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` (MOD) — 精确 `head -c` 提取
4. `include/version.mk`, `.config` (MOD) — 版本号 v7.1

### v7.2
1. `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` (MOD) — 5GHz 面板显示 `whnat`
2. `include/version.mk`, `.config` (MOD) — 版本号 v7.2

### v7.3
1. `files/etc/opkg/distfeeds.conf` (ADD) — 根文件系统出厂禁用外部包源
2. `include/version.mk`, `.config` (MOD) — 版本号 v7.3
3. `docs/archive/5.30-v5.3-artifacts/` (ORG) — v5.3 历史资料归档

---


## 编译记录

| 时间 | 版本 | 操作 | 结果 |
|------|------|------|------|
| 2026-06-06 | V5 | `make -j16` 全量编译 | 成功，约1h |
| 2026-06-07 | V5 | `make package/install target/install` | 成功，修复shadow |
| 2026-06-07 | v5.1 | `make package/mtk/drivers/mt_wifi7/compile` + `make package/install target/install` | 成功，约260s |
| 2026-06-07 | v5.1 | `make dirclean` 后全量编译 (`make -j16`) | 成功，约1h |
| 2026-06-07 | v5.1 | 添加 `CONFIG_VERSION_FILENAMES=y` 后重新生成镜像 | 成功 |
| 2026-06-07 | v5.2 | `make package/mtk/drivers/mt_hwifi/compile` + `make package/install target/install` | 待编译 |
| 2026-06-14 | v6.0 | `make dirclean && make -j$(nproc) V=s` 全量编译（已修复 `.config` 版本号配置） | 失败：`340-mtd-spinand-Support-dosilicon.patch` 的 Makefile hunk 不匹配 6.6.94 内核 |
| 2026-06-14 | v6.0 | 修复 `340-mtd-spinand-Support-dosilicon.patch` 的 Makefile hunk 后重新全量编译 | 失败：`iw-full` 与默认 `iw` 包冲突，都提供 `/usr/sbin/iw` |
| 2026-06-14 | v6.0 | 取消 `CONFIG_PACKAGE_iw`，保留 `iw-full` 后重新全量编译 | ✅ 成功，产出 `immortalwrt-v6.0-...-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb` |
| 2026-06-14 | v6.1 | 补回 Argon 主题、恢复脚本改进、修复 e2p hotplug 备用后全量编译 | ✅ 成功，产出 `immortalwrt-v6.1-...-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb` |
| 2026-06-14 | v6.2 | 增强 e2p 调试日志、写入用户配置 overlay 后全量编译 | ✅ 成功，产出 `immortalwrt-v6.2-r33490-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `6e9877a51932642fa20698066e1d18bb28f42874285fb640019060a77fe9d1fe` |
| 2026-06-14 | v6.2-fix | 新增 `rootfs_data` 自动创建 hook、root 空密码、WiFi 默认禁用后重新打包 | ✅ 成功，产出 `immortalwrt-v6.2-r33490-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `3efd199475582c8e683bd329d8784bafb4a3602e913af72f8cc3d9235d854d39` |
| 2026-06-14 | v6.2-final | 回退无线配置与密码到 v5.3 可用状态，保留 `rootfs_data` 自动创建 hook 后重新打包 | ✅ 成功，产出 `immortalwrt-v6.2-r33490-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `7865eb4a299d7911a794e64b130bd9a9ae182c14f3c7ee8f059abb77c2c343e7` |
| 2026-06-14 | v6.2-rtm | 移除硬编码 overlay 配置、root 空密码、取消镜像签名后重新打包 | ✅ 成功，产出 `immortalwrt-v6.2-r33490-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `fcfd3ba7a65db5105da377a4e41f193bf059951c2ef21895b1785c8dbc4ca15e`，命令 `make target/install BUILD_KEY=` |
| 2026-06-13 | v7.0 | 修复 e2p `dd bs` 过大问题、root 空密码双重保护、版本升级到 v7.0 后全量编译 | ✅ 成功，产出 `immortalwrt-v7.0-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `4c70ada79c0182754dec7da4ecef55570bab427a30bc875be9215c05f489ad1c`，命令 `make dirclean && make -j$(nproc) V=s && make target/install BUILD_KEY=` |
| 2026-06-13 | v7.1 | e2p 精确提取修复（`head -c`）、hotplug 备用修正、l1profile 缺失降级 | 代码已修改，未单独产出固件；验证合并入 v7.2 全量编译 |
| 2026-06-13 | v7.2 | 在 v7.1 基础上增加 5GHz `whnat` 显示修复、MT7988 firmware/feed 调查后全量编译 | ✅ 成功，产出 `immortalwrt-v7.2-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `f1d235c8bb2c2dc443586065e4ec03cf6e86780f2e4a4d9696881e7b4e28612c`，命令 `make dirclean && make -j$(nproc) V=s && make target/install BUILD_KEY=` |
| 2026-06-13 | v7.3 | 加固 P0-1 外部包源禁用（`files/etc/opkg/distfeeds.conf` overlay）后增量编译 | ✅ 成功，产出 `immortalwrt-v7.3-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`，SHA256 `8f4d2c3ce510ff7ffc2328551fc016f6ababe8d088414ade132628a049938edc`，命令 `make -j$(nproc) V=s && make target/install BUILD_KEY=` |

---


## 附录：V4阶段遗漏的设备适配文件

以下文件在V4阶段为适配TL-7DR7230 v2而修改/新增，因属于基础设备支持而未在主记录中详细列出：

| # | 文件 | 类型 | 说明 |
|---|------|------|------|
| 1 | `package/boot/uboot-mediatek/Makefile` | MOD | 添加 `mt7988_tplink_tl-7dr7230-v2` U-Boot目标配置 |
| 2 | `package/boot/uboot-mediatek/patches/472-add-tplink_tl-7dr72x0.patch` | ADD | U-Boot补丁：支持TL-7DR72x0系列 |
| 3 | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` | ADD | TL-7DR系列共用设备树（CPU、内存、PCIe、USB、GMAC、交换机） |
| 4 | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts` | ADD | TL-7DR7230 v1设备树 |
| 5 | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts` | ADD | TL-7DR7230 v2设备树（基于v1，修改LED GPIO） |
| 6 | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7250-v1.dts` | ADD | TL-7DR7250 v1设备树 |
| 7 | `target/linux/mediatek/filogic_a73/base-files/etc/board.d/01_leds` | MOD | 添加v1/v2的LED配置（lan1-lan4、wan） |
| 8 | `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` | MOD | 添加v1/v2的网络接口配置（lan1-4 + wan） |
| 9 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/04_set_netdev_label` | MOD | 增加 `of_node/openwrt,netdev-name` 读取支持 |
| 10 | `target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh` | MOD | 添加v1/v2到fit_do_upgrade和magic_check支持列表 |
| 11 | `target/linux/mediatek/filogic_a73/config-6.6` | MOD | 增加 `CONFIG_MTD_SPI_NAND_DOSILICON=y` |
| 12 | `target/linux/mediatek/filogic/base-files/lib/upgrade/platform.sh` | MOD | 添加v1/v2/7250到升级平台列表 |
| 13 | `target/linux/mediatek/image/filogic_a73.mk` | MOD | 重构TL-7DR镜像定义，提取共用 `tplink_tl-7dr-common` 模板 |
| 14 | `target/linux/mediatek/patches-6.6/9993.patch` | ADD | **内核设备树补丁**：在 `mt7988a.dtsi` 中添加 `wed@15010000`、`wocpu_dlm@151E8000`、`wocpu_boot@15194000`、`wocpu_data@4F700000` 等 WARP/WOCPU 节点，以及 `wocpu0/1/2_emi`、`wmcpu-reserved` 预留内存。这是闭源 `mt_wifi7` + WARP 驱动正常工作的基础。 |
| 15 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/04_set_netdev_label` | MOD | 增加 `of_node/openwrt,netdev-name` 读取支持，用于从设备树重命名网络接口 |
| 16 | `target/linux/mediatek/image/filogic.mk` | MOD | 空行追加（无实质变更） |