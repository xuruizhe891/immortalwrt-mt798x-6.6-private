# 历史 ECR 源码复查报告

> **生成时间**：2026-06-20  
> **仓库**：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`  
> **分支**：`tmp/v8.1-work`  
> **HEAD**：`a3d81a24 fix: correct TL-7DR7230 v2 sysupgrade FIT magic check and mediatek cpufreq display`  
> **设备**：TP-Link TL-7DR7230 v2（MT7988D + MT7992 BE7200）  
> **复查方式**：7 个子 agent 逐行阅读关键源码 + 主助手复核  

---

## 1. 复查目的

用户要求把历次 ECR（Engineering Change Record）问题的修复方案重新检查一遍，看看历史记录里的结论是否与当前 `0621V2` 仓库的源码一致，避免历史方案被错误记录或遗漏。复查完成后，把结论固化成文档，后续版本不再重复排查。

---

## 2. 复查范围与对应文件

| 历史阶段 | ECR/问题 | 关键文件 |
|---|---|---|
| V4 | thermal cooling-maps 编译错误 | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` |
| V4 | HNAT `ppd_dev_setting()` NULL panic | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` |
| V4/V5 | dosilicon SPI-NAND 支持 | `target/linux/mediatek/patches-6.6/340-mtd-spinand-Support-dosilicon.patch` |
| V5 | WiFi EEPROM/MAC 随机地址 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` |
| V5 | 禁用不存在的 second_card | `configs/tl-7dr7230-v2.config` |
| V5 | root 空密码 | `package/base-files/files/etc/shadow` |
| v5.1 | 包源 404（`filogic_a73` → `filogic`） | `include/version.mk` + `target/linux/mediatek/filogic_a73/target.mk` |
| v5.1 | WiFi e2p 时序（preinit 提前提取） | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` |
| v5.1 | SKU 检测不稳定（BE6500/BE7200 双值） | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` |
| v5.1 | 固件文件名含版本号 | `configs/tl-7dr7230-v2.config` |
| v5.2 | warp_woctrl 日志噪音 | `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` |
| v6.0/v6.1 | Argon 主题预装 | `configs/tl-7dr7230-v2.config` |
| v6.1 | e2p hotplug 兜底 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |
| v6.2 | rootfs_data 自动创建 | `package/base-files/files/lib/preinit/79_create_rootfs_data` |
| v6.2 | 镜像签名禁用 / sysupgrade FIT 校验 | `configs/tl-7dr7230-v2.config` + `target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh` |
| v6.2 | root 空密码 | `package/base-files/files/etc/shadow` |
| v7.x | e2p 精确提取（head -c） | `85_wifi_e2p` / `10-mt7992-e2p` / `wifi_e2p.init` |
| v7.2 | 5GHz 面板 whnat 显示 | `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` |
| v8.1 | MTK 闭源包恢复 / feeds 同步 | `configs/tl-7dr7230-v2.config` + `package/base-files/files/etc/uci-defaults/99_disable-distfeeds` |
| v8.1 | CPU 频率显示 | `package/emortal/autocore/files/generic/cpuinfo` |
| v8.1 | coremark 3 线程 | `configs/tl-7dr7230-v2.config` |

---

## 3. 复查结果总表

| ECR/问题 | 当前状态 | 与历史结论是否一致 | 优先级 | 备注 |
|---|---|---|---|---|
| SKU 硬编码 BE7200 | **已回退**，函数恢复读取 strap 寄存器 | ❌ 否 | 🔴 P0 | 必须修复，影响射频/DFS/eeprom merge |
| e2p preinit hook `85_wifi_e2p` | 正确实现 head -c + MAC patch + fallback BIN patch | ✅ 是 | 🟢 低 | 第一道防线 OK |
| e2p hotplug `10-mt7992-e2p` | 功能正确，但 `$$date` 日志拼写错误 | ⚠️ 部分 | 🟡 P2 | 顺手修复日志 |
| `wifi_e2p.init` | 仍是旧 `dd bs=$count`，无 MAC patch | ❌ 否 | 🟡 P1 | 第三道防线不完整，建议对齐 |
| HNAT NULL 检查 | `ppd_dev_setting` / `do_hnat_mape_w2l_fast` 均有保护 | ✅ 是 | 🟢 低 | 无需修复 |
| warp_woctrl 日志级别 | 仍为 `WARP_DBG_OFF` | ❌ 否 | 🟡 P2 | 建议改 INF，减少日志噪音 |
| 5GHz whnat UI | `whnat` 仍在 `is_dbdc_main` 分支内 | ❌ 否 | 🟡 P1 | 建议移出，改善用户体验 |
| VERSION_SUBTARGET / %S | `target.mk` 已设，`version.mk` 未使用 | ❌ 否 | 🟡 P1 | 建议恢复，避免 opkg 404（虽有 overlay 兜底） |
| `CONFIG_second_card` | 当前启用 `CONFIG_second_card=y` | ❌ 否 | 🟡 P1 | 历史 V5 要求禁用，需确认是否仍适用 |
| 版本号 | `CONFIG_VERSION_NUMBER="v8.0"` | ⚠️ 滞后 | 🟡 P2 | 应同步为 `v8.1` |
| root 密码 | 当前为 `admin` | ⚠️ 与历史空密码不同 | 🟡 P2 | 按用户当前要求保留 admin |
| rootfs_data hook | 存在且逻辑正确 | ✅ 是 | 🟢 低 | — |
| sysupgrade FIT magic | v2 已改为 `d00dfeed` 检查 | ✅ 是 | 🟢 低 | — |
| 镜像签名禁用 | `CONFIG_SIGNED_PACKAGES`/`CONFIG_SIGNATURE_CHECK` 已禁 | ✅ 是 | 🟢 低 | — |
| cpuinfo cpufreq | mediatek 分支已恢复 policy0 读取 | ✅ 是 | 🟢 低 | — |
| coremark 3 线程 | `CONFIG_COREMARK_NUMBER_OF_THREADS=3` | ✅ 是 | 🟢 低 | — |
| Argon 主题 | `luci-theme-argon` / `luci-app-argon-config` 已启用 | ✅ 是 | 🟢 低 | — |
| iw-full 冲突 | 仅 `iw-full` 启用，无 `iw` | ✅ 是 | 🟢 低 | — |
| dosilicon patch | patch 存在且 Makefile hunk 正确 | ✅ 是 | 🟢 低 | — |
| thermal cooling-maps | 已删除 `cpu@3` 引用 | ✅ 是 | 🟢 低 | — |
| feeds URL | `99_disable-distfeeds` 已改为 24.10-SNAPSHOT | ✅ 是 | 🟢 低 | 与 `CONFIG_VERSION_REPO` 一致 |

---

## 4. 关键不一致项详细说明

### 4.1 SKU 未硬编码为 BE7200（🔴 P0）

- **历史结论**：v5.1 起 `mt7992_get_sku_decision()` 应强制返回 `MT7992_SKU_BE7200_MT7975_MT7979`，避免 strap 寄存器读取不稳定导致 BE6500/BE7200 双值。
- **当前代码**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` 第 810–859 行恢复为上游原始 strap 读取逻辑。
- **影响**：SKU 返回值会传播到 `is_cal_free_ic()`、A-Die merge、chip capability init、eeprom 默认 bin 路径选择、testmode、DFS `BW80DedicatedZWSupport` 等 6 处关键路径，可能导致 TX 功率表、天线映射、校准数据合并、DFS 行为异常。
- **复核意见**：必须修复。这是历次版本最重要的硬件适配之一，当前仓库因为重新初始化而丢失。

### 4.2 `wifi_e2p.init` 仍是旧提取逻辑（🟡 P1）

- **历史结论**：v7.1 要求三道防线全部改为 `head -c` 精确提取，并 patch 真实 MAC 与 fallback BIN。
- **当前代码**：`package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` 第 32 行仍使用 `dd if=$input_dev of=/lib/firmware/$FIRMWARE bs=$count skip=$offset count=1`，且无 MAC patch、无 fallback BIN patch。
- **影响**：preinit hook 与 hotplug 兜底已覆盖绝大多数场景，init 脚本作为第三道防线被触发概率低；但一旦被触发，仍会生成错误 e2p 或默认 MAC。
- **复核意见**：建议修复。让三道防线行为一致，降低边缘 case 风险。

### 4.3 `include/version.mk` 未使用 `VERSION_SUBTARGET`（🟡 P1）

- **历史结论**：v5.1 修复包源 404，要求 `version.mk` 中 `%S` 替换优先使用 `VERSION_SUBTARGET`，`target.mk` 设置 `VERSION_SUBTARGET:=filogic`。
- **当前代码**：`target/linux/mediatek/filogic_a73/target.mk` 第 4 行已设置 `VERSION_SUBTARGET:=filogic`，但 `include/version.mk` 第 98 行仍使用 `$(BOARD)/$(SUBTARGET)`。
- **影响**：如果 overlay `99_disable-distfeeds` 未生效或首次启动失败，默认 `distfeeds.conf` 会指向 `.../mediatek/filogic_a73/packages`，返回 404。
- **复核意见**：建议修复。`99_disable-distfeeds` 只是运行时兜底，buildroot 层面的 `%S` 替换仍是第一层保护。

### 4.4 `CONFIG_second_card=y` 与历史结论冲突（🟡 P1）

- **历史结论**：ECR-V5-002 认为 TL-7DR7230 v2 只有一张 MT7992 无线卡，要求注释掉 `CONFIG_second_card=y` 与 `CONFIG_second_card_name="MT7992"`。
- **当前代码**：`configs/tl-7dr7230-v2.config` 第 352–353 行仍启用。
- **影响**：闭源驱动可能尝试初始化不存在的第二卡，导致启动报错或无线接口异常。但 `mt_wifi7` 的 `l1profile` 生成逻辑是否真的会为单 PCIe 设备创建第二张卡，还需实际验证。
- **复核意见**：**建议按历史结论禁用**。当前配置与历史明确记录相冲突，且设备确实只有一颗 MT7992（PCIe x2 单芯片双频）。如后续验证发现必须启用，再更新本文档。

### 4.5 5GHz 面板不显示 `whnat`（🟡 P1）

- **历史结论**：v7.2 将 `whnat` 移出 `is_dbdc_main` 分支，使 5GHz 高级设置也显示“无线硬件加速”。
- **当前代码**：`wireless-mtk.js` 第 1069–1080 行 `whnat` 仍只在 `is_dbdc_main` 分支内渲染。
- **影响**：底层 WED/WOCPU 仍可能工作，但用户会误以为 5GHz 没有硬件加速。
- **复核意见**：建议修复，属于用户体验问题。

### 4.6 `warp_woctrl` 日志级别未降低（🟡 P2）

- **历史结论**：v5.2 将 `can't get reset control, rst_warp=-517` 的日志级别从 `WARP_DBG_OFF` 改为 `WARP_DBG_INF`，因为该失败无害，`warp_wo_reset()` 会用寄存器复位。
- **当前代码**：`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` 第 233 行仍为 `WARP_DBG_OFF`。
- **影响**：日志中会持续出现该信息，造成噪音。
- **复核意见**：建议修复，改动极小。

### 4.7 版本号 `v8.0` 与当前阶段 `v8.1` 不一致（🟡 P2）

- **当前代码**：`configs/tl-7dr7230-v2.config` 第 341 行 `CONFIG_VERSION_NUMBER="v8.0"`。
- **影响**：固件文件名和 `/etc/openwrt_version` 显示 `v8.0`，与分支名 `tmp/v8.1-work` 和工程记录阶段 v8.1 不符。
- **复核意见**：应改为 `v8.1`。

### 4.8 root 密码 `admin` 与历史空密码不同（🟡 P2）

- **历史结论**：v6.2/v7.x 按用户要求改为空密码。
- **当前代码**：`package/base-files/files/etc/shadow` 为 SHA-256 `admin`。
- **复核意见**：按用户本轮最终决定保留 `admin`，但需在文档中记录。后续如用户再次要求空密码，按最新要求执行。

---

## 5. 已确认正确的修复项

以下历史 ECR 在当前仓库源码中已正确实现，无需再修：

1. **HNAT NULL 检查**：`hnat_nf_hook.c` 的 `ppd_dev_setting()` 末尾与 `do_hnat_mape_w2l_fast()` 均有 NULL 保护，其他 `g_ppdev` 使用路径也有检查。
2. **rootfs_data 自动创建 hook**：`package/base-files/files/lib/preinit/79_create_rootfs_data` 逻辑正确，`INITRAMFS=1` 跳过、ubi 存在性检查、`ubimkvol -N rootfs_data -m` 均齐全。
3. **sysupgrade FIT magic**：`platform_check_image()` 对 v2 检查 `d00dfeed`。
4. **镜像签名禁用**：`.config` 中 `SIGNED_PACKAGES` 与 `SIGNATURE_CHECK` 已注释禁用。
5. **CPU 频率显示**：`cpuinfo` 已恢复 mediatek 分支读取 `policy0/cpuinfo_cur_freq`。
6. **coremark 3 线程**：`CONFIG_COREMARK_NUMBER_OF_THREADS=3`。
7. **Argon 主题 / iw-full / dosilicon patch / thermal cooling-maps**：均正确。
8. **feeds URL**：`99_disable-distfeeds` 已改为 24.10-SNAPSHOT，与 `CONFIG_VERSION_REPO` 一致。

---

## 6. 建议修复清单（按优先级）

| 优先级 | 文件路径 | 修改内容 |
|---|---|---|
| 🔴 P0 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` | `mt7992_get_sku_decision()` 强制返回 `MT7992_SKU_BE7200_MT7975_MT7979`，并添加 `rz:` 注释头 |
| 🟡 P1 | `configs/tl-7dr7230-v2.config` | 注释掉 `CONFIG_second_card=y` 和 `CONFIG_second_card_name="MT7992"` |
| 🟡 P1 | `include/version.mk` | `%S` 替换改为优先使用 `$(VERSION_SUBTARGET)` |
| 🟡 P1 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | 改为 `head -c` 精确提取，补齐 MAC patch 与 fallback BIN patch |
| 🟡 P1 | `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` | 将 `whnat` 移出 `is_dbdc_main` 分支 |
| 🟡 P2 | `configs/tl-7dr7230-v2.config` | `CONFIG_VERSION_NUMBER="v8.1"` |
| 🟡 P2 | `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` | `WARP_DBG_OFF` → `WARP_DBG_INF`，并加说明文字 |
| 🟡 P2 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 修正 `$$date` 为 `$(date ...)` |
| 🟡 P2 | `package/base-files/files/etc/shadow` | 按用户要求保留 `admin`，并在本文档记录 |

---

## 7. 修复后验证计划

1. 重新执行 `make defconfig` / `make menuconfig`，确认：
   - `CONFIG_VERSION_NUMBER="v8.1"`
   - `CONFIG_second_card` 未启用
   - `CONFIG_PACKAGE_luci-theme-argon=y`
   - `CONFIG_COREMARK_NUMBER_OF_THREADS=3`
2. 编译 `package/mtk/drivers/mt_wifi7` 后检查：
   - `mt7992.c` 中字符串包含 `forced for TL-7DR7230`
   - `warp_woctrl.c` 字符串包含 `using register reset instead`
3. 检查生成镜像：
   - 固件文件名含 `v8.1`
   - `unsquashfs -cat root.squashfs etc/opkg/distfeeds.conf` 中 targets 路径为 `mediatek/filogic`
   - `unsquashfs -cat root.squashfs etc/shadow` 第一行为 admin hash
4. 刷机后验证：
   - `dmesg | grep SKU:` 只显示 `#1.MT7992-BE7200-7975-7979`
   - `ls -l /lib/firmware/e2p` 大小为 1427456 字节
   - LuCI 5GHz 高级设置出现“无线硬件加速”
   - 网页 sysupgrade 不报错
   - overlay 可写

---

## 8. 子 agent 报告要点附录

### agent-39（mt7992.c SKU）
- 结论：SKU 硬编码已回退，必须修复。
- 还发现 `MT7992_CBTOP_GPIO_ADIE_NUM_STRAP_SHIF` / `COMBATION_STRAP_SHIF` 拼写缺 `T`，但属上游既有问题，不影响判断。

### agent-40（e2p 三道防线）
- `85_wifi_e2p` 正确；`10-mt7992-e2p` 功能正确但 `$$date` 拼写错；`wifi_e2p.init` 仍是旧 `dd` 且无 MAC patch。
- 建议对齐 `wifi_e2p.init` 到 preinit 方案。

### agent-41（hnat_nf_hook.c）
- 历史 NULL 检查已实现，无需修复。
- 额外发现 magic number `1234` 可读性差，建议未来用命名宏（非本次必须）。

### agent-42（warp_woctrl.c）
- 日志级别修复已回退，建议恢复 `WARP_DBG_INF`。
- `rz:` 标记头缺失。

### agent-43（wireless-mtk.js）
- `whnat` 仍在 `is_dbdc_main` 分支内，v7.2 修复已回退。
- 同提交曾追加 `sae-mixed` 加密模式，当前也缺失，建议一并补回。

### agent-44（version.mk + target.mk）
- `VERSION_SUBTARGET:=filogic` 保留，但 `version.mk` 的 `%S` 未使用它，404 风险回退。

### agent-45（tl-7dr7230-v2.config）
- 多数配置正确，但发现 `CONFIG_second_card=y` 启用、版本号 `v8.0`、`CONFIG_VERSION_REPO` 与 v7.4 的 24.10.2 设计不同步（当前已按用户要求统一为 24.10-SNAPSHOT，故不构成问题）。

---

## 10. 本次会话后续修复记录（2026-06-20）

已根据用户逐项确认实施以下修复（尚未提交）：

| 复查项 | 修改文件 | 修改摘要 |
|---|---|---|
| SKU 硬编码 BE7200 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` | `mt7992_get_sku_decision()` 强制返回 `MT7992_SKU_BE7200_MT7975_MT7979` |
| 单卡确认 | `configs/tl-7dr7230-v2.config` | 注释 `CONFIG_second_card` 与 `CONFIG_second_card_name` |
| distfeeds %S | `include/version.mk` | `%S` 优先使用 `$(VERSION_SUBTARGET)` |
| e2p init 兜底 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | 改为 `head -c` 精确提取，补齐 MAC patch 与 fallback BIN patch |
| 5GHz whnat UI | `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` | `whnat` 移出 `is_dbdc_main` 分支 |
| 版本号 | `configs/tl-7dr7230-v2.config` | `CONFIG_VERSION_NUMBER="v8.1"` |
| warp 日志噪音 | `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` | `WARP_DBG_OFF` → `WARP_DBG_INF` |
| hotplug 日志时间戳 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 修正 `$$date` 为 `$(date ...)` |

验证：
- `make defconfig` 成功，`.config` 中 `CONFIG_VERSION_NUMBER="v8.1"`、 `# CONFIG_second_card is not set`。
- `sh -n` 通过 `wifi_e2p.init`、`10-mt7992-e2p`。

## 9. 文档维护说明

- 本报告保存于 `tmp/ai-sessions/ECR_REVIEW_20260620.md`。
- 后续版本在修改上述源码时，应同步更新本报告的对应条目。
- 如果某项“建议修复”已实施并验证，请在该条目前标记 `✅ 已修复` 并补充 commit hash。
- 新增 ECR 时，应在第 3 节总表和第 4 节详细说明中追加条目，保持本文档为最新复查结果。
