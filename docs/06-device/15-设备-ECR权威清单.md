# ECR 权威处置清单（全版本，源码核验基准）

> 本清单把以下来源归并为设备适配历史变更的单一权威记录：
> - `docs/06-device/16-设备-ECR历史归档.md`：历史 ECR 编号与原始记录，覆盖 V4 – v7.5。
> - `docs/06-device/CHANGELOG_DEVICE-设备专属变更日志.md`：截至 v7.3 的设备侧摘要（历史文件，不再维护）。
> - `tmp/ai-sessions/ECR_REVIEW_20260620.md`：2026-06-20 源码复核，部分结论已被下条纠正。
> - `tmp/ai-sessions/MTK_CODE_REVIEW_20260622.md`：2026-06-22 代码事实地图，多处与源码现状不符。
> - `tmp/ai-sessions/历史ECR真相与处置表-20260626.md`：以源码现状为准的最新纠正依据。
>
> **核验基准**：分支 `tmp/v9-work`，HEAD `07051feef3`（2026-06-27 全驱动阅读完成）。
> **归并去向**：本清单先提交 `tmp/v9-work`；并入 `main` 需用户另行授权。上述来源文档暂全部保留，待用户确认后再决定是否精简或标注废止。

---

## 一、编号与状态约定

- **历史条目**沿用既有 `ECR-版本-序号` 编号（例如 `ECR-7.4-001`），原编号一律保持不变，不抹除、不改写，以保住可追溯性。
- **v8.0 及以后阶段**历史上没有建立 ECR 编号。经用户确认继续启用 `ECR-版本-序号` 体系，本清单为这些改动正式补号（`ECR-v8.0-NNN`、`ECR-v8.1-NNN`、`ECR-v8.1-debug-NNN`、`ECR-v9.0-NNN`）。该编号体系待登记进 `docs/01-rules.md` 第 7.2 节合法代号表（需用户授权后写入）。
- **被撤销/作废的旧 ECR**：原编号保留并维持「作废」状态，在说明里注明「已由 ECR-vX-NNN 取代」，由新版本号的 ECR 承接当前事实。不把旧编号改写成新编号。
- 状态取值含义：
  - **已处理**：改动已落地，并经编译或源码核验；
  - **保留**：当前源码符合当初修复意图，维持不动；
  - **订正**：历史文档结论有误或已过时，本清单以源码现状更正；
  - **作废**：该条已无对象，或被后续 ECR 取代；
  - **判断项**：须用户拍板，或须实机刷机验证后才能定论。
- 优先级用中文描述（必须修复 / 建议修复 / 可延后），不使用字母数字优先级代号。

---

## 二、历史 ECR 总表（V4 – v7.5）

> 主题为一句话概括，完整原始记录见 `16-设备-ECR历史归档.md`。带「见第五节」的条目，其历史结论已被源码核验订正。

### v7.5 / v7.4

| 编号 | 主题 | 状态 | 说明 |
|---|---|---|---|
| ECR-7.5-001 | 版本号升级到 v7.5 | 已处理 | 被后续版本号取代 |
| ECR-7.4-001 | 恢复被精简包并启用用户态包源 | 已处理 | 用户态源后在 v8.1 改为 24.10-SNAPSHOT，ECR-v9.0-008 将其固定到 24.10.6 release（见第六节） |
| ECR-7.4-002 | 版本号升级到 v7.4 | 已处理 | 被后续版本号取代 |
| ECR-7.4-003 | 补 tc-full/ucode，明确不加 hostapd-utils | 已处理 | 闭源 mt_wifi7 用 mtwifi-cfg/iwpriv，hostapd_cli 对 ra0/rai0 无效 |

### v7.3

| 编号 | 主题 | 状态 | 说明 |
|---|---|---|---|
| ECR-7.3-001 | 根文件系统默认禁用外部包源 | 已处理 | 保留；与 ECR-6.0-008 同向加固 |
| ECR-7.3-002 | 版本号升级到 v7.3 | 已处理 | 被后续版本号取代 |
| ECR-7.3-003 | 为 9 个关键文件添加 `rz:` 标记头 | 保留 | 上游同步保护机制，见第六节 |
| ECR-7.3-004 | 修正 C 文件 `rz:` 头位置以保留版权声明 | 已处理 | 保留 |
| ECR-7.3-005 | 新增本地 Git 可视化/辅助工具 | 已处理 | 开发辅助，不入固件 |

### v7.2

| 编号 | 主题 | 状态 | 说明 |
|---|---|---|---|
| ECR-7.2-001 | 5GHz 面板显示无线硬件加速开关 | 保留（订正） | whnat 已移出 is_dbdc_main，历史"已回退"判断不成立，见第五节 |
| ECR-7.2-002 | MT7988 WOCPU firmware 更新调查 | 已处理 | 仅调查，未替换 |
| ECR-7.2-003 | feeds update 检查用户态包版本 | 已处理 | — |
| ECR-7.2-004 | 版本号升级到 v7.2 | 已处理 | 被后续版本号取代 |

### v7.1 / v7.0

| 编号 | 主题 | 状态 | 说明 |
|---|---|---|---|
| ECR-7.1-001 | e2p 提取改精确 `head -c` | 保留 | 提取逻辑保留；MAC 写入块已由 ECR-v9.0-005 撤销 |
| ECR-7.1-002 | 修复 hotplug 备用脚本顶层 `local` | 已处理 | 保留 |
| ECR-7.1-003 | hotplug 备用脚本同步 patch fallback BIN | 订正 | fallback BIN 的 MAC patch 块已由 ECR-v9.0-005 撤销（无效死代码） |
| ECR-7.1-004 | preinit 缺 l1profile 时降级默认值 | 已处理 | 保留 |
| ECR-7.1-005 | 版本号升级到 v7.1 | 已处理 | 被后续版本号取代 |
| ECR-7.0-001 | 修复 WiFi EEPROM (e2p) 提取失败 | 保留 | 提取逻辑保留 |
| ECR-7.0-002 | root 空密码双重保护 | 作废 | 已由 ECR-v8.1-004 取代（改 admin，属用户策略，见第七节） |
| ECR-7.0-003 | 版本号升级到 v7.0 | 已处理 | 被后续版本号取代 |
| ECR-7.0-004 | MT7988 WOCPU firmware 调查 | 已处理 | 仅调查，未替换 |

### v6.x

| 编号 | 主题 | 状态 | 说明 |
|---|---|---|---|
| ECR-6.1-001 | 补回 Argon 主题 | 已处理 | 保留 |
| ECR-6.1-002 | 恢复脚本支持保留当前 root 密码 | 已处理 | 桌面脚本，不入固件 |
| ECR-6.1-003 | WiFi e2p 备用 hotplug | 保留 | 提取保留；MAC 写入已由 ECR-v9.0-005 撤销 |
| ECR-6.1-004 | 版本号升级到 v6.1 | 已处理 | 被后续版本号取代 |
| ECR-6.1-005 | v6.1 刷机后 e2p MAC patch 仍失败（加调试） | 订正 | 根因为 e2p MAC 写入无效，已由 ECR-v9.0-005 订正结论 |
| ECR-6.2-001 | 用户备份配置写入固件 overlay | 作废 | 已由 ECR-6.2-008 取代（改外部脚本） |
| ECR-6.2-002 | 版本号升级到 v6.2 | 已处理 | 被后续版本号取代 |
| ECR-6.2-003 | 更新修改清单并说明 AP/桥接模式 | 已处理 | — |
| ECR-6.2-004 | preinit hook 自动创建 rootfs_data UBI 卷 | 保留 | 由 ECR-v8.1-003 承接 |
| ECR-6.2-005 | root 密码改为空密码 | 作废 | 已由 ECR-6.2-010 再 ECR-v8.1-004 取代 |
| ECR-6.2-006 | 默认禁用 WiFi 避免 MLO 内核 panic | 作废 | 根级 `files/` 已移除，已无对象（判断项闭环，见第七节） |
| ECR-6.2-007 | 回退无线配置与密码到 v5.3 可用状态 | 已处理 | 历史回退 |
| ECR-6.2-008 | 移除硬编码 overlay，改独立应用脚本 | 已处理 | 保留方案（外部 apply-my-config.sh） |
| ECR-6.2-009 | 取消镜像签名，修复网页 sysupgrade 校验 | 已处理 | 保留 |
| ECR-6.2-010 | root 密码最终设为空密码 | 作废 | 已由 ECR-v8.1-004 取代（改 admin） |
| ECR-6.0-001 | WiFi 固件更新为 BE7200-20260310 | 作废（订正） | 已由 ECR-v9.0-001 取代（回退源码树 2024-trunk） |
| ECR-6.0-002 | 调整 rootfs 分区并精简包 | 已处理 | 部分精简包后在 ECR-7.4-001 恢复 |
| ECR-6.0-003 | 预装用户常用工具包 | 已处理 | — |
| ECR-6.0-004 | 同步 0613 上游更新 | 已处理 | — |
| ECR-6.0-005 | 版本号 v6.0 | 已处理 | 被后续版本号取代 |
| ECR-6.0-006 | 保留 `luci-app-turboacc-mtk` | 保留 | — |
| ECR-6.0-007 | 修正目标设备选择 | 已处理 | — |
| ECR-6.0-008 | 禁用外部 distfeeds.conf | 保留 | 历史指向 24.10-SNAPSHOT，ECR-v9.0-008 固定到 24.10.6，见第六节 |
| ECR-6.0-009 | 修复首页 CPU MHz 显示 | 已处理 | 由 ECR-v8.1-005 承接 |
| ECR-6.0-010 | WPA3/OWE 支持确认 | 已处理 | 由 ECR-v8.1-007 扩展（WPA2/WPA3 混合模式） |
| ECR-6.0-011 | 补全预装用户工具包 | 已处理 | — |
| ECR-6.0-012 | 修复 dosilicon SPI-NAND patch 的 Makefile hunk | 保留 | — |
| ECR-6.0-013 | 工程文档重命名并统一命名方式 | 已处理 | — |
| ECR-6.0-014 | 修复 `iw-full` 与 `iw` 包冲突 | 已处理 | 由 ECR-v8.1-013 重新处理（iw 升 6.17） |

### v5.x / V5 / V4

| 编号 | 主题 | 状态 | 说明 |
|---|---|---|---|
| ECR-v5.2-001 | warp_woctrl 日志级别优化 | 保留（订正） | 活动驱动 mt_wifi7 `warp_woctrl.c:237` 为 INF，符合修复意图，见第五节 |
| ECR-v5.2-002 | 版本号 v5.2 | 已处理 | 被后续版本号取代 |
| ECR-v5.1-001 | 包源 404 修复（filogic_a73 → filogic） | 订正 | `version.mk:98` 已用 VERSION_SUBTARGET、`target.mk:4` 设 filogic，无 404 风险，见第五节 |
| ECR-v5.1-002 | WiFi e2p 时序修复 | 订正 | e2p MAC 写入路径已由 ECR-v9.0-005 撤销 |
| ECR-v5.1-003 | SKU 硬编码 BE7200 | 已处理 | v9.1-debug commit `7f78670470` 已将 mt_hwifi 也改为硬编码 BE7200（删除 49 行 strap/efuse 逻辑），两驱动统一。见第七节 |
| ECR-v5.1-004 | 固件文件名包含版本号 | 已处理 | 保留 |
| ECR-v5.0-001 | WiFi EEPROM/MAC 随机地址修复 | 订正 | eeprom 默认 MAC 两版均不可靠，真实 MAC 由用户态建立；已由 ECR-v9.0-005 订正 |
| ECR-v5.0-002 | 禁用第二 WiFi 卡 | 已处理 | configs 早禁用，`.config` 漂移由 ECR-v9.0-002 对齐 |
| ECR-v5.0-003 | 版本号 V5 | 已处理 | 被后续版本号取代 |
| ECR-v5.0-004 | root 空密码 | 作废 | 已由 ECR-v8.1-004 取代（改 admin） |
| ECR-v5.0-005 | 包源更新 | 已处理 | — |
| ECR-v4.0-001 | mt7988d thermal cooling-maps 编译错误 | 保留 | 原修复解决编译错误；v9.1-debug commit `7f78670470` 补了 cooling-map 缺 trip 属性（`trip = <&cpu_trip_hot>`），thermal framework 完整闭环 |
| ECR-v4.0-002 | HNAT PPD NULL 指针 panic | 保留 | — |
| ECR-v4.0-003 | wpad-openssl 缺失 | 保留 | — |
| ECR-v4.0-004 | filogic 子目标 LED pattern 续行符错误 | 已处理 | — |
| ECR-v4.0-005 | filogic 子目标网络配置错误 | 已处理 | — |
| ECR-v4.0-006 | dosilicon SPI-NAND 支持 | 保留 | — |
| ECR-v4.0-007 | 版本号 V4 | 已处理 | 被后续版本号取代 |
| ECR-v4.0-008 | root 密码 admin | 已处理 | 与当前状态一致 |

---

## 三、v8.0 / v8.1 / v8.1-debug 变更登记（新补 ECR 编号）

> 这些条目历史上无编号，此处正式补号。多数设备侧结论标「待刷机验证」，与当时备份口径一致。

### v8.0（设备适配基线在 v8.1 分支重做）

| 编号 | 主题 | 文件 | 提交 | 状态 |
|---|---|---|---|---|
| ECR-v8.0-001 | 设备适配基线重建（DTS 四件 + image/filogic_a73.mk + uboot patch 472） | `target/linux/mediatek/dts/*7dr7230*`、`image/filogic_a73.mk`、`patches/472-add-tplink_tl-7dr72x0.patch` | `b172b0b1` | 已处理（编译验证） |
| ECR-v8.0-002 | 历史 ECR 修复回迁（SKU 硬编码、e2p bin、second_card 关闭等） | `mt7992.c`、`configs/tl-7dr7230-v2.config` | `2537a653` | 已处理（v9.1 实机日志确认：`SKU: #1.MT7992-BE7200-7975-7979 (forced for TL-7DR7230 v2)`） |
| ECR-v8.0-003 | 配置与版本号统一、删根 `.config` | `configs/tl-7dr7230-v2.config` | `4cab5978` | 已处理 |

### v8.1

| 编号 | 主题 | 文件 | 提交 | 状态 |
|---|---|---|---|---|
| ECR-v8.1-001 | mtwifi-cfg 健壮性（nanosleep、defer timeout、清旧日志） | `mtwifi_utils.lua`、`mtwifi_cfg` | 未记录 | 已处理（文本检查） |
| ECR-v8.1-002 | U-Boot 删 7250v1 死代码 | `patches/472-add-tplink_tl-7dr72x0.patch` | 未记录 | 已处理 |
| ECR-v8.1-003 | rootfs_data 自动创建 hook | `package/base-files/files/lib/preinit/79_create_rootfs_data` | `31d72010` | 已处理（v9.1 实机日志确认：UBIFS rootfs_data 挂载成功） |
| ECR-v8.1-004 | root 密码改 admin（SHA-256）+ 禁镜像签名 | `package/base-files/files/etc/shadow`、`configs/*.config` | `e37fe24e` | 已提交（取代 ECR-7.0-002/6.2-005/6.2-010/V5-004；判断项见第七节） |
| ECR-v8.1-005 | sysupgrade FIT magic 修正（ustar→d00dfeed）+ cpuinfo 频率显示 | `filogic_a73/.../platform.sh`、`autocore/.../cpuinfo` | `e53c8865`、`a3d81a24` | 已处理（v9.1 实机日志确认：FIT 正确检测 U-Boot 2025.10 并选择 config-1） |
| ECR-v8.1-006 | MTK 闭源包恢复 + feeds 切 24.10-SNAPSHOT | `configs/*.config`、`uci-defaults/99_disable-distfeeds` | `c950e8a5` | 已处理；用户态源已由 ECR-v9.0-008 固定到 24.10.6，见第六节 |
| ECR-v8.1-007 | WPA2/WPA3 混合模式 + GCMP-256 cipher | `wireless-mtk.js`、`mtwifi_defs.lua` | `0380779f` | 已处理（v9.1 实机日志确认：wpad 正常启动、客户端正常认证关联） |
| ECR-v8.1-008 | BSS Color 第一版：dat 硬写 48/52 | `wireless-mtk.js`、dat 模板 | `95caf7e1` | 作废（已由 ECR-v8.1-009 取代） |
| ECR-v8.1-009 | BSS Color 改驱动 auto 255 + 字段对齐 he_bss_color | `wireless-mtk.js`、`mtwifi_cfg`、`mtwifi.sh`、`mt7992.b0/b1.dat` | `18005715` | 已处理（取代 ECR-v8.1-008；三层链路 v9 二次复核全通） |
| ECR-v8.1-010 | apcli/sta enc2dat 空值保护 | `mtwifi_cfg` | `b39404ce` | 已处理 |
| ECR-v8.1-011 | 锁掉 luci-app-mtk 避免双面板冲突 | `configs/tl-7dr7230-v2.config` | `6101a6e3` | 已处理 |
| ECR-v8.1-012 | 补齐 7230v2 专属构建项（uboot v2 define + ATF spim-nand-ddr3 + TARGET_PROFILE） | `package/boot/uboot-mediatek/Makefile`、`configs/*.config` | `45284ed5` | 已处理（编译通过） |
| ECR-v8.1-013 | iw 同步上游 6.17（删 001/300 patch 解冲突） | `package/network/utils/iw/` | `8d20cbf2`（源 `0d470b90`） | 已处理（取代 ECR-6.0-014；见第六节上游策略） |
| ECR-v8.1-014 | 上游同步副作用 patch 失配处理（libpcap/dnsmasq/odhcpd/ppp/iproute2/busybox） | 各包 patches | `0b95fe21`、`de5cb6fb`、`e43645ae`、`61b1f2d7` | 已处理（编译通过） |
| ECR-v8.1-015 | 网络拓扑硬写入 | — | — | 作废（用户最终决定不写入） |

### v8.1-debug

| 编号 | 主题 | 文件 | 提交 | 状态 |
|---|---|---|---|---|
| ECR-v8.1-debug-001 | cipher UI 限制（移除 TKIP/TKIP+CCMP）+ 版本号 v8.1-debug | `wireless-mtk.js`、`configs/*.config` | `1fe0084a` | 已处理（与 v8.1 二进制等价，仅 UI + 版本字串差异；8.1-debug 已放弃） |

---

## 四、v9 工作区变更登记（本会话 tmp/v9-work，新补 ECR 编号）

| 编号 | 主题 | 提交 | 状态 |
|---|---|---|---|
| ECR-v9.0-001 | 固件代际回退至源码树 2024-trunk，关闭外部 BE7200-20260310 | `027440b8` | 已处理（取代 ECR-6.0-001；待编译核 `WIFI_RAM_CODE_MT7992_1_1.bin` md5=da1193） |
| ECR-v9.0-002 | `.config` 对齐设备配置禁用 second_card（修重建漂移） | `8d31dc76` | 已处理（完成 ECR-v5.0-002 对齐） |
| ECR-v9.0-003 | 固件事件入口补 wlan_idx 边界校验，防 entry_get 越界野指针崩溃 | `9c249287`、`b6a73871` | 已处理（v9.1 实机日志无 panic，确认修复有效） |
| ECR-v9.0-004 | capi.c `dev_send_frame_qos_null` 补 wlan_idx 边界校验 | `e42f4f14` | 已处理 |
| ECR-v9.0-005 | 撤销 e2p MAC 写入块（无效死代码）+ 订正 e2p/MAC 结论 | `4ae442d0`、`e566afb2` | 已处理（取代/订正 ECR-v5.0-001、v5.1-002、6.1-005 的 e2p 结论） |
| ECR-v9.0-006 | 删除 luci-app-mtk 死代码 dat2uci/uci2dat + shuci.lua | `645fd9f8` | 已处理（删除四要素见下） |
| ECR-v9.0-007 | 删除 mt_wifi7/mt_hwifi 残留 hostapd.conf 老样例 | `9062d123` | 已处理（删除四要素见下） |
| ECR-v9.0-008 | 用户态软件源从 24.10-SNAPSHOT 固定到 24.10.6 release | 已处理 | 内核态 6.6.94 不动，仅换用户态；distfeeds + 编译 feeds 两处统一钉到 24.10.6（见第六/七节）；核心库 ABI 已核与 24.10.6 一致。注：另有 `CONFIG_VERSION_REPO` 仍指 24.10-SNAPSHOT，属本条漏网，已由 ECR-v9.0-009 补齐 |
| ECR-v9.0-009 | 版本号字串统一为 v9（`.config` 与 `configs` 两处原为 v8.1 / v8.1-debug），并把 `CONFIG_VERSION_REPO` 从 24.10-SNAPSHOT 补齐到 24.10.6（补全 ECR-v9.0-008 的源统一） | `8d344f39` | 已处理（改前快照 tag `wip/pre-version-v9-repo-20260626-035204`、桌面同名 tar） |
| ECR-v9.0-010 | mtwifi 加密补 CCMP-256：`mtwifi_defs.lua` enc2dat 新增 5 条 CCMP256 映射（sae/sae-mixed/psk2/psk-mixed/owe），`wireless-mtk.js` 写回白名单与 cipher 下拉补 `ccmp256`，并为 `sae-mixed`/`owe` 暴露 cipher 下拉 | `3aeb203a` | 已处理（改前快照 tag `wip/pre-cipher-ccmp256-20260626-041434`；TKIP 系列仅 hwtype!=mtwifi 给，闭源驱动 TKIP 不稳故意排除；EAP 不加，6GHz 仅 sae/owe） |
| ECR-v9.0-011 | e2p MAC 二进制写入修复 三脚本同步（85_wifi_e2p + 10-mt7992-e2p + wifi_e2p.init） | `b8d0260f` | **已撤销**（`1b7ed42efb` revert）。技术上可行（wifi_e2p.init 在驱动加载前 patch `/lib/firmware/e2p` 偏移 0x04/0x0A），但被 dat 方案（ECR-v9.0-012）取代。撤销原因：dat 路径更规范，与其他设备（7299）一致 |
| ECR-v9.0-012 | 02_network 为 7230 v1/v2 新增 WiFi MAC 分配（`MacAddress_Default`→dat→`MacAddress`），修复 rai0/br-lan MAC 冲突 | `17b30ef` | **已提交未编译**。方案：从 factory 0x1e001c 读 base MAC，band0=base+2、band1=base+3，写入 `MacAddress_Default` 到 dat 文件。mtwifi_cfg 读取后转为 `MacAddress` 字段，驱动通过 `cmm_profile.c:8823` `RTMPGetKeyParameter("MacAddress")`→`PD_SET_ADMIN_ADDRESS`→`bLocalAdminMAC=TRUE` 生效。**不在 v9.1 编译固件（`68062b92a6`）祖先链上** |
| ECR-v9.0-013 | DTS band@0/band@1 MAC 修正——band@1 改用 mac-address-increment | `33e87e8` | **无效提交**。MT7992 闭源驱动全代码 0 次调用 `of_get_mac_address()`/`nvmem_get_mac()`，DTS nvmem-cells 对当前驱动是死属性。commit message 描述具有误导性（暗示 DTS 修正能解决 MAC 问题）。仅作为标准 mt76 驱动的备选路径保留 DTS 写法。**不在 v9.1 编译固件祖先链上** |

### ECR-v9.1-debug 新增修复（14 项，分支 `v9.1-debug`，HEAD `68390adaea`）

| 编号 | 主题 | 对应提交 | 说明 |
|---|---|---|---|
| ECR-v9.1-debug-001 | cmm_fw_uni_event.c LocDone 补 IS_WCID_VALID 守卫（补全 ECR-v9.0-003） | `a1adebcc22` | 33 个 entry_get 调用点中最后 1 个未保护路径 |
| ECR-v9.1-debug-002 | U-Boot patch 472 移除 `.dtsi` 中冗余 `/dts-v1/` | `a1adebcc22` | .dtsi 包含文件不应声明 /dts-v1/，仅 .dts 需要 |
| ECR-v9.1-debug-003 | wireless-mtk.js 删除 mu_beamformer/hidden/wmm 重复注册 | `a1adebcc22` | 后注册覆盖前注册，保留带 depends 的正确版本 |
| ECR-v9.1-debug-004 | mt_hwifi SKU 硬编码 BE7200（闭合 ECR-v5.1-003） | `7f78670470` | 删 49 行 strap/efuse，改为 14 行无条件返回，两驱动统一 |
| ECR-v9.1-debug-005 | common.dtsi cooling-maps 补 trip 属性（闭合 ECR-v4.0-001） | `7f78670470` | trip=<&cpu_trip_hot>，thermal framework 完整闭环 |
| ECR-v9.1-debug-006 | BssidNum 从硬编码 4 恢复为按 VIF 数量动态计算 | `4735ba5c8a` | 原来永远写 4 个 BSSID，单 VIF 也能设 4 个 SSID |
| ECR-v9.1-debug-007 | .config 关闭 RX_PROCESS_WORKQUEUE | `4735ba5c8a` | 疑似 QDMA Tx hang 元凶，改用 NAPI |
| ECR-v9.1-debug-008 | turboacc restart 后 WiFi 恢复 | `312febb3bc` | start_service 补 ifconfig ra0/rai0 up |
| ECR-v9.1-debug-009 | 02_network MTD 分区名统一（Factory→factory） | `312febb3bc` | 与内核 mtd 分区名匹配 |
| ECR-v9.1-debug-010 | platform.sh 移除死代码 | `312febb3bc` | 删除重复 mt7988a-rfb case |
| ECR-v9.1-debug-011 | uci-defaults 启用以太网 DMA hang 自动恢复 | `1e2e7ac4b7` | 防止 GMAC DMA 挂死导致断网 |
| ECR-v9.1-debug-012 | 升级脚本 4 个 bug：mtk_nand $root_ubidev 未定义/$gz 未赋值/FIT 零长度无保护、mtk_mmc 管道错误静默吞掉 | `da82c17b1d` | 修复 sysupgrade 升级失败隐患 |
| ECR-v9.1-debug-013 | LuCI 控件整理：删 force_ax + 9 个 RADIUS 空壳 + VHT_SGI 双写；增 sr_enable + legacy_rates + 8 个中文标签 | `68390adaea` | Device Advanced 控件 +8 个、加密页 -9 个空壳 |
| ECR-v9.1-debug-014 | mtwifi_cfg: SREnable + BasicRate（legacy_rates）写入适配 | `68390adaea` | 与 ECR-v9.1-debug-013 配套的后端实现 |



### ECR-v9.0-006 删除四要素

- 删除时间：2026-06-26。
- 删除原因：`luci-app-mtk` 不在 `.config`，不编入固件；`dat2uci`/`uci2dat` 仅定义、全仓无调用点；`shuci.lua` 仅被这两函数 require。属确认无入口的死代码。
- 影响范围：`package/mtk/applications/luci-app-mtk/root/usr/lib/lua/mtkwifi.lua`（删原 1698–1746 行两函数）、整删 `shuci.lua`。不影响任何编入固件的功能。
- 备份位置：标签 `wip/pre-v9-drop-deadcode-20260626-021128`；桌面 `~/桌面/repo-bk-v9-drop-deadcode-20260626-021128.tar`。

### ECR-v9.0-007 删除四要素

- 删除时间：2026-06-26。
- 删除原因：两份为上游 WPA2 样例，无 HE/EHT 字段，无 Makefile/脚本引用，不打包不生效。
- 影响范围：删 `mt_wifi7/.../scripts/hostapd.conf`、`mt_hwifi/.../scripts/hostapd.conf`。无功能影响。
- 备份位置：同标签 `wip/pre-v9-drop-deadcode-20260626-021128` 与同一桌面 tar。

---

## 五、被订正的历史结论（以当前 HEAD 源码为准）

> 来源：`历史ECR真相与处置表-20260626.md`。`ECR_REVIEW_20260620.md` 与 `MTK_CODE_REVIEW_20260622.md` 中相反结论一律以本节为准。

| 主题 | 历史文档曾称 | 当前源码实际（文件:行） | 处置 |
|---|---|---|---|
| 5GHz whnat 显示 | 已回退，仍在 is_dbdc_main 内 | `wireless-mtk.js:1075-1076` whnat 已无条件添加，is_dbdc_main(1069) 仅 gate beacon_int | 已修好，订正文档 |
| sae-mixed / cipher | 缺失，cipher 受限 | `wireless-mtk.js:1546/1650` sae-mixed 在位；cipher 限 auto/ccmp/gcmp256 属闭源驱动有意取舍 | 在位，订正文档 |
| BSS Color UI→dat 链路 | 链路不通，dat 硬写 48/52 | 三层全通：UI `he_bss_color`(wireless-mtk.js:1097) → netifd(mtwifi.sh:17) → mtwifi_cfg(596-598) → mtwifi_defs.lua:103；dat 模板均 255(auto) | 历史结论错误，订正 |
| version.mk 子目标 | 未用 VERSION_SUBTARGET、有 404 风险 | `version.mk:98` 已用、`filogic_a73/target.mk:4` 设 filogic | 修复在位，订正 |
| warp_woctrl 日志级别 | 已回退为 OFF | 活动驱动 mt_wifi7 `warp_woctrl.c:237` 为 INF | 符合修复意图，保留 |
| SKU 硬编码 | 已回退读 strap | mt_wifi7 `mt7992.c:816-823` 无条件返回 BE7200；v9.1-debug commit `7f78670470` 已同步改 mt_hwifi 为硬编码 BE7200 | 两驱动统一，已处理 |
| e2p / MAC | 随机 MAC 已修；时序待修 | 三脚本 MAC 写入块 v9 已撤销，仅留 `head -c` 提取；真实 MAC 由 `board.d/02_network`、`hotplug.d/ieee80211/11_fix_wifi_mac` 建立 | v9 撤销干净。注：v5.2/v5.3 首启同为 00 开头固定 eeprom MAC，eeprom 默认 MAC 两版均不可靠，不宣称"恢复 v5.2 干净行为" |
| second_card | 已禁用 | `configs:351` not set，但 `.config:5946` 曾漂移 =y | v9 已对齐禁用（ECR-v9.0-002） |
| root 密码 | 反复 admin↔空，现 admin | `package/base-files/files/etc/shadow:1` 为 admin 的 SHA-256 哈希 | 判断项，用户决定保持 admin |
| v6.2 禁 WiFi / 硬编码 overlay | 已回退/改外部脚本 | 根级 `files/` 不存在，无 disabled='1'、无硬编码 overlay | 已无对象，闭环 |

---

## 六、上游同步策略

- **远端关系**：上游 `origin = https://github.com/padavanonly/immortalwrt-mt798x-6.6.git`，单向仅拉取（pull-only），只从上游拉取，本仓不向其推送。拉取冲突由用户主导审查。
- **本地修改标记**：设备侧关键改动用 `rz:` 注释标记（ECR-7.3-003/004 建立），便于上游同步时 `grep "rz:"` 识别并保护，避免被上游覆盖。
- **删除类改动的同步约定**：ECR-v9.0-006/007 删除的两组对象都是上游闭源包内的死代码/老样例。若上游后续更新重新带回（`luci-app-mtk` 的 `dat2uci`/`uci2dat`/`shuci.lua`、或 `hostapd.conf` 样例），同步后按本清单记录重做删除，并追加一条 ECR 登记。删除不影响编入固件的功能，无需阻断上游同步。
- **iw 6.17 修复依赖**：ECR-v8.1-013 的修复靠 cherry-pick 外部提交 `0d470b90`（落地为本仓 `8d20cbf2`），动作是删 `001-nl80211_h_sync.patch` 与 `300-wiphy_radios.patch`。换源或 rebase 后须确认该修复仍在，否则 `iw-full` 会再次因 patch 冲突编译失败。
- **驱动配置守则**：`MTK_WIFI7_PROFILING_SUPPORT` 必须保持 not set。若误开 =y，`mt_wifi7/Makefile` 会用驱动 profiles 目录整体覆盖 `wifi-profile` 的 dat 模板（丢 RED_Enable/RxEnhanceEn/MloSyncTx/EDCCARegion，b1.dat DFS 反转）。当前 `.config:5918` 为 not set，符合。
- **用户态软件源策略（ECR-v9.0-008，已处理）**：**内核态保持 6.6.94 不动**，只把用户态软件源从滚动的 `24.10-SNAPSHOT` 固定到 24.10 系列最新稳定版 `24.10.6` release（用户态包不依赖内核补丁号，本仓不降内核）。已改两处：`feeds.conf.default`（编译 feeds，由 `;openwrt-24.10` 滚动分支钉到 24.10.6 精确提交 packages `ffe6ebe7` / luci `6ac4a039` / routing `cd05be68` / telephony `92892fa2`）与 `99_disable-distfeeds`（运行时 distfeeds.conf 五条 src/gz 改为 `releases/24.10.6/packages/aarch64_cortex-a53/{base,luci,packages,routing,telephony}`）。运行时只保留 5 条用户态源，`kmod` 与 `core`（targets/.../packages）两条内核绑定源故意不写。lib 依赖面已核对：内置库 ABI 版本化包名与 24.10.6 逐项一致（libopenssl3/libubox20240329/libubus20250102/libuci20250120/libucode20230711/libnl-tiny1/libjson-c5/libpcre2/libudebug/libiwinfo20230701/libustream-openssl20201210 等），无高危错配；wolfssl 未内置故无冲突；openssl 内置 3.5.6 较 feed 3.0.19 新但 ABI 名同为 libopenssl3、3.x 向后兼容。架构名 `aarch64_cortex-a53` 路径已实测可达。另注：编译期 `CONFIG_VERSION_REPO` 此前仍指 24.10-SNAPSHOT（决定镜像首启前内置的 distfeeds.conf），已由 ECR-v9.0-009 一并补齐到 24.10.6；至此 `feeds.conf.default`、`99_disable-distfeeds`、`CONFIG_VERSION_REPO` 三处全部统一。

---

## 七、判断项与验证状态

> 2026-06-27 更新：以下条目已根据 v9.1 实机日志（`7230 v9.1 r0+326-06270220启动日志.txt`，4057 行）逐项核对，将已验证项从「判断项」更新为「已确认」。

1. **SKU 双驱动树背离**：已确认并已处理。v9.1 实机日志中五次打印 `SKU: #1.MT7992-BE7200-7975-7979 (forced for TL-7DR7230 v2)`，证实 mt_wifi7 驱动活跃且 SKU 硬编码正确。v9.1-debug commit `7f78670470` 已将 mt_hwifi 也同步改为硬编码 BE7200，两驱动一致。

2. **root 密码**：当前为 admin 哈希（非空）。按用户决定保持不动。

3. **用户态源切换（ECR-v9.0-008，已处理）**：内核态 6.6.94 不动；用户态 distfeeds + 编译 feeds 已从 24.10-SNAPSHOT 固定到 24.10.6 release。核对结果：内置用户态库 ABI 版本化包名与 24.10.6 逐项一致；下载路径实测可达；iw 6.17 cherry-pick 仍在位；MTK_WIFI7_PROFILING_SUPPORT 保持 not set。

4. **固件代际回退验证（ECR-v9.0-001）**：须编译后核 rootfs 内 `WIFI_RAM_CODE_MT7992_1_1.bin` md5 值，确认外部 BE7200-20260310 未参与打包。日志中无法直接验证此 MD5。

5. **最终验证关口（v9.1 实机日志已验证项）**：
   - WiFi panic：v9.1 全量日志无 panic/oops/BUG/call trace → **已消失**，ECR-v9.0-003/004 修复有效
   - band1 MAC：rai0 与 br-lan 同为 `f8:ce:21:50:1a:97`（冲突）。**ECR-v9.0-012 已提交修复（commit `17b30ef`），但不在 v9.1 编译固件祖先链上，待下次编译刷机验证**。v9.1 固件不含任何 MAC 修复——`17b30ef`（02_network）和 `33e87e8`（DTS，无效）均非 `68062b92a6` 的祖先
   - SKU 实际生效：**已确认**（见第 1 条）
   - procd ubus 循环：v9.1 日志无 ubus 错误循环 → **已消失**
   - 固件代际稳定性：v9.1 正常启动，rootfs_data 挂载成功，WiFi 初始化完成，客户端可连接
   - HNAT：`mediatek_soc_hnat: ppe num = 3`，3 个 PPE 实例活动正常

6. **HNAT 加速档位（LUCI 只显两档）**：LUCI 加速页由 `luci-app-turboacc-mtk` 提供，当前只出 Disable + MediaTek HNAT 两项。根因：后端 `luci.turboacc:23` 对 mt798x 有意关闭软件分载；`fast-classifier.ko`/`shortcut-fe-cm.ko` 未编进固件。判断项：是否扩展更多加速档，需用户决定。

7. **mtwifi 加密选项**：已确认齐全。v9.1 实机日志显示 wpad 正常启动，客户端正常完成认证关联（`ap_peer_auth_req_at_idle_action`/`ap_cmm_peer_assoc_req_action` 序列完整）。

---

## 八、与旧文档的归并关系

- 本清单为设备适配历史变更的权威记录，归并了开头所列来源。
- 历史细节（每条 ECR 的完整字段表）仍保留在 `16-设备-ECR历史归档.md`，本清单只给一句话主题 + 状态 + 依据。
- `ECR_REVIEW_20260620.md`、`MTK_CODE_REVIEW_20260622.md` 中与第五节冲突的结论一律以本清单为准。
- 已执行：`ECR-版本-序号` 编号体系已登记进 `docs/01-rules.md` 第 7.2 节（提交 c4d63f40）。待用户授权后再执行：是否删除或标注废止来源文档；是否把本清单并入 `main`。

---

## 九、2026-06-27 全驱动阅读验证（v9 阶段）

> 7 批 12 个子 agent 逐行阅读全部核心驱动模块（约 250K+ 行 C 代码），交叉验证 ECR 全 18 条。详细发现见 `docs/05-research/07-WiFi-驱动深度阅读.md` 第 7-14 节。

### ECR 18 条交叉验证结果

| ECR | 结论 |
|-----|------|
| 第 1 条（RADIUS_Key） | cmm_wpa.c 无 RADIUS_Key 引用，PMK 走 pSecConfig->PMK。不影响 PSK/SAE |
| 第 2 条（22 字段） | ap_cfg.c 为命令分发表，Set 实现在 cmm_sec.c/cmm_cfg.c |
| 第 3 条（dat 7 项） | mtwifi_cfg 运行时覆盖逻辑已验证 |
| 第 4 条（Spatial Reuse） | sr_cmd.c 是 802.11ax Spatial Reuse（非 System Error Recovery），文档描述正确 |
| 第 9 条（BSS Color） | 全路径确认：dat→bss_color_profile_enable→deliver_bss_color→HW |
| 第 16 条（MAC 冲突） | 全路径 6 条写入验证，module_param mac 为死代码 |
| 第 17 条（state:2） | BSS 瞬时竞态，自动恢复 |
| 第 18 条（DBDC 误踢） | ap_inf_close 不发送 Deauth |

### 新发现摘要

1. mt7992.c 三个空函数 + BBPInit stub（带"todo"）
2. module_param mac 为死代码（mt_wifi_init 未使用）
3. DBDC MAC 回退 `[0]|=0x8/0xc` 原地副作用
4. SAE 编译门控：CFG80211=y 时 sae.c 不编译
5. bn_lib.c 纯软件大整数，无 CE/RNG 硬件加速
6. NL80211_CMD_SET_PMK 不存在（全走 vendor 扩展）
7. BeaconPeriod 全局共享（双频架构缺陷）
8. WFA 违规：WEP 跳过 4-way 握手直接关联
9. PCIe 两级重映射非原子操作
10. BSS Color 碰撞恢复机制完整路径（bss_color.c）
