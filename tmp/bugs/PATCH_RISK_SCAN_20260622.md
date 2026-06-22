# PATCH_RISK_SCAN_20260622: patch 阶段失败风险预扫描

> 日期：2026-06-22
> 分支：`tmp/v8.1-work`
> HEAD：`0ec9a2e7`
> 触发：commit `48d71e35`（2026-06-21 上游同步）已升级多个包的 tarball 版本但未清理旧 patch，已累计在 BUG-001 ~ BUG-004 中观察到 4 次同类失败。
> 任务：在下一次编译启动前，主动预扫描所有可能产生同类 patch 失配的包，给出风险清单。
> 评估方式：仅做元数据级（作者 + 日期 + patch 路径 + 当前 PKG_VERSION），**不实际应用 patch**。

---

## 1. 扫描覆盖

- commit `48d71e35` 改动的 `package/` 子目录（不含 `package/mtk/*`、`package/feeds/*`、`package/base-files/*`、`target/linux/*`）：24 个
- 其中**有 `patches/` 目录**的包：18 个
- 其中已有 `patches-disabled/`（说明前期已发现失配）的包：4 个（libpcap / dnsmasq / odhcpd / ppp，对应 BUG-001~004）
- 涉及的 patch 文件总数：约 100 个

---

## 2. 风险等级判定准则

| 等级 | 准则 |
|---|---|
| 🔴 高 | patch 来自上游主线作者（如 dnsmasq Simon Kelley、ppp Paul Mackerras、kernel.org 作者）**且** patch 日期 ≤ 当前 PKG_VERSION 的 release 日期；或本仓已有同名 BUG 记录、同类升级套路。**建议主 agent 在下次编译前预先 `mv` 进 `patches-disabled/`。** |
| 🟡 中 | patch 是 OpenWrt 维护者写的「上游 cherry-pick / 临时 fix」，且日期接近 / 早于 PKG_VERSION。可能被 tarball 改写但未必失配，建议保留+紧盯首轮编译。 |
| 🟢 低 | patch 是 OpenWrt **本地功能 patch**（如 dropbear `pubkey_path`、iproute2 `ip_tiny`、busybox `add_lock_util` 等），上游不会合入，patch 内容长期稳定，失配概率小。 |

---

## 3. 全量包级风险表

| 包 | PKG_VERSION | patches/ | 上游作者 patch | 风险等级 | 建议 |
|---|---|---|---|---|---|
| `package/libs/libpcap` | 1.10.6 | 3（DSA 2 个已 disable）| 102 (Yousong 2019), 300 (Linus L 2020) | 🟡 中 | 保留，但 300-batadv 已多年未维护，留意 |
| `package/libs/mbedtls` | 3.6.6 | 4 | 001/002 (Viktor 2026-04) | 🟡 中 | 上游 PR 性质，留意 v3.6.7 后冗余 |
| `package/libs/openssl` | 3.5.6 | 9 | 010 (nbd 2025-12) | 🟢 低 | 全部 OpenWrt-local |
| `package/libs/wolfssl` | 5.9.1 | 1 | – | 🟢 低 | 本地 hardening 关闭 |
| `package/network/config/netifd` | git 2025-05-23 | 1 | – | 🟢 低 | mtk-wifi 兼容（虽在 netifd 下但属本仓适配）|
| `package/network/ipv6/odhcp6c` | git 2026-01-25 | 无 | – | – | 无 patches/ |
| `package/network/services/dnsmasq` | 2.91 | 8（3 个已 disable）| **100 (Kevin Darbyshire-Bryant 2020, dnsmasq 上游/OpenWrt 双重维护者)** | 🔴 高 | 见第 4 节 #1 |
| `package/network/services/dropbear` | 2025.89 | 9 | – | 🟢 低 | 全部 OpenWrt-local |
| `package/network/services/odhcpd` | git 2026-03-16 | 0（1 个已 disable）| – | – | BUG-003 已处理 |
| `package/network/services/ppp` | 2.5.2（src 2024-12-31）| 19（1 个已 disable）| **102 (Shiji Yang 2024-10-04), 103 (Tan Zien 2024-10-01)** | 🔴 高 | 见第 4 节 #2、#3 |
| `package/network/services/uhttpd` | git 2025-10-03 | 无 | – | – | 无 patches/ |
| `package/network/utils/ethtool` | 6.15 | 1 | 0001 (Daniel Golle 2025-02-12) | 🟢 低 | OpenWrt-config 开关 |
| `package/network/utils/iproute2` | 6.18.0 | 24 | **001-0 (David Ahern 2026-01 kernel.org), 001-1 (Jonas K 2026-01), 010/011 (D.Binacchi 2024-09 musl), 012 (Natanael Copa 2024-08 musl gcc14), 301 (Akhilesh 2025-12)** | 🔴 高 | 见第 4 节 #4~#8 |
| `package/network/utils/ipset` | 7.24 | 1 | – | 🟢 低 | libgen.h 本地 fix |
| `package/network/utils/iw` | 6.17 | 4 | 010 (Hauke 2021) | 🟢 低 | OpenWrt-local |
| `package/network/utils/tcpdump` | 4.99.6 | 2 | – | 🟢 低 | tcpdump_mini 本地 |
| `package/system/procd` | git 2026-03-13 | 无 | – | – | 无 patches/ |
| `package/system/rpcd` | git 2025-12-03 | 2 | – | 🟢 低 | mtk iwinfo 本仓 |
| `package/system/ubus` | git 2025-12-02 | 无 | – | – | 无 patches/ |
| `package/system/uci` | git 2025-12-02 | 无 | – | – | 无 patches/ |
| `package/utils/busybox` | 1.37.0（2024-05-20 release）| 17 | **530 (Uwe K-K 2022-10, PRE release)**, 002 (Natanael 2024-10 POST), 003 (Radoslav 2025-04 POST), 600 (Dominick 2025-04 POST) | 🟡→🔴（仅 530）| 见第 4 节 #9 |
| `package/utils/e2fsprogs` | 1.47.3 | 4 | 010 (Christian 2025-10) | 🟢 低 | OpenWrt configure 开关 |
| `package/utils/f2fs-tools` | 1.16.0（2023-10-24 release）| 1 | **100 (Jaegeuk Kim 2024-10-24, f2fs 原 maintainer, POST release)** | 🔴 高 | 见第 4 节 #10 |
| `package/utils/jsonfilter` | git 2026-03-16 | 无 | – | – | 无 patches/ |

合计：高风险 **5 个包 / 10 个 patch**，中风险 **4 个包**，低风险 **9 个包**。

---

## 4. 高风险 patch TOP 10（按建议处置优先级）

> 命名约定：「patch 路径 — 一句话理由」
> 这些 patch 的失配模式与 BUG-001~004 完全同构：tarball 升级后上游已合入或文件已重构，旧 patch 上下文与新源码不再匹配。

1. **`package/network/services/dnsmasq/patches/100-remove-old-runtime-kernel-support.patch`**
   作者 Kevin Darbyshire-Bryant（dnsmasq 上游/OpenWrt 双重维护者），2020-04-05 的老 patch，删除 dnsmasq 对 2.x 内核兼容代码；dnsmasq 2.91 中相关运行时分支已重构。**和 BUG-002 同包**。

2. **`package/network/services/ppp/patches/102-pppd-make-pid-directory-before-create-the-pid-file.patch`**
   作者 Shiji Yang（immortalwrt 维护者），2024-10-04，PRE ppp 2.5.2（2024-12-31）。ppp 2.5.2 changelog 已含 pid 处理改进，高度可能冗余。**和 BUG-004 同包同套路**。

3. **`package/network/services/ppp/patches/103-pppd-crypto-fix-gcc-14-build.patch`**
   作者 Tan Zien，2024-10-01，PRE ppp 2.5.2 release。GCC-14 build fix 在 2.5.2 中本身已经原生处理（同 BUG-004 的 101 patch）。**强烈建议预先 disable**。

4. **`package/network/utils/iproute2/patches/001-0-Update-kernel-headers.patch`**
   作者 David Ahern（kernel.org / iproute2 上游 maintainer），2026-01-15。iproute2 6.18.0 必然已带最新 kernel headers，本 patch 极可能 100% 冗余。

5. **`package/network/utils/iproute2/patches/001-1-tc-cake-add-cake_mq-support.patch`**
   作者 Jonas Köppeler，2026-01-05。iproute2 6.18.0 changelog 通常含 tc/cake 改进，cake_mq 可能已合入。

6. **`package/network/utils/iproute2/patches/010-bridge-mst-fix-a-musl-build-issue.patch`** 和 **`011-bridge-mst-fix-a-further-musl-build-issue.patch`**
   作者 Dario Binacchi，2024-09-22。距 iproute2 6.18.0 已 1.5 年，几乎肯定已合入。

7. **`package/network/utils/iproute2/patches/012-libnetlink-fix-build-with-musl-and-gcc-14.patch`**
   作者 Natanael Copa（Alpine Linux），2024-08-08，老 musl + gcc-14 修复，6.18.0 极可能已合入。

8. **`package/network/utils/iproute2/patches/301-fix-UINT_MAX-undeclared-with-build-with-musl-libc.patch`**
   作者 Akhilesh Nema，2025-12-02。半年前的 musl 修复，6.18.0 可能含。

9. **`package/utils/busybox/patches/530-nslookup-ensure-unique-transaction-IDs-for-the-DNS-queries.patch`**
   作者 Uwe Kleine-König，2022-10-08，PRE busybox 1.37.0 release（2024-05-20）。距 release 1.5 年，几乎肯定已上游合入。

10. **`package/utils/f2fs-tools/patches/100-f2fs-tools-use-stdbool.h-instead-of-bool.patch`**
    作者 Jaegeuk Kim（f2fs **原 maintainer**，kernel.org），2024-10-24，POST f2fs-tools 1.16.0（2023-10）release——若 PKG_VERSION 升 1.17/1.18 则极可能已合入。当前 1.16.0 状态下**可能仍可应用**，但需密切关注。

---

## 5. 建议行动（供主 agent 决策）

- **立即 disable 候选（编译前）**：上面 #1 ~ #9 共 9 个 patch，**建议在下次 `make` 之前主动 `mv` 进对应 `patches-disabled/`**，可显著减少后续逐个失败的次数。
- **保持监视**：#10、以及 mbedtls 001/002、libpcap 300-batadv 等中风险条目，首轮编译过 patch 阶段即可放心。
- **本扫描局限**：未实际 `quilt push` 验证，可能存在「日期早但 hunk 上下文仍稳定」的假阳性；反之也可能漏掉某些 hunk 已被上游悄悄改动的 patch。请把本清单当作概率排序，而非确定结论。

---

## 6. 参考

- 已记录 BUG：`tmp/bugs/BUG-00{1,2,3,4}-*.md`
- 上游同步 commit：`48d71e35`（2026-06-21）
- 本次扫描脚本：仅 `git show --stat` + `grep -m1 From|Date` + 路径列举，无副作用。
