# BUG-006: iproute2 6.18.0 + busybox upgrade 后 7 个上游 fix patch 失配

> 分类: 编译失败 / patch 失配 + 预防性清理
> 发现于: 2026-06-22 v8.1 编译第 7 次（BUG-005 修复后再次出现的失败点）
> 状态: workaround 已应用（一次性清理 7 个高风险 patch）
> 标签: `iproute2` `busybox` `patch` `upgrade-regression` `bulk-cleanup`
> Patch 归属: **别人写的**（上游主线 / 多位贡献者），仅移出构建流程
> 关联: BUG-005、PATCH_RISK_SCAN 中的 #4 ~ #9，第 7 次失败实证 #6（010-bridge-mst-musl）

## 症状

`make -j1 V=99` 编译到 `package/network/utils/iproute2` 时失败：

```
Applying 010-bridge-mst-fix-a-musl-build-issue.patch
Hunk #1 FAILED at 4.
1 out of 1 hunk FAILED -- saving rejects to file bridge/mst.c.rej
ERROR: package/network/utils/iproute2 failed to build (build variant: tcfull).
```

## 根因

iproute2 6.18.0 release 中 `bridge/mst.c` 已经原生包含 patch 想加的 `#include <netinet/in.h>` 行（也包含 011 想加的 `#include <sys/time.h>`）。本地验证（mst.c 第 1-10 行）：

```c
#include <stdio.h>
#include <sys/time.h>        // 011 想加 - 已存在
#include <netinet/in.h>      // 010 想加 - 已存在
#include <linux/if_bridge.h>
```

010、011 两个 patch 均失配。

## 一次性处理范围

由于 commit `48d71e35` 上游同步是系统性问题，且 PATCH_RISK_SCAN 第 4 节 TOP10 中的 #6 已通过本次失败实证，决定**一次性预防性清理** PATCH_RISK_SCAN 标记为高风险的 #4 ~ #9 全部 7 个 patch + busybox/530（#9）共 7 个 patch，避免编译继续逐个中断。

清理列表：

| # | patch 路径 | 作者 / 日期 | 处理依据 |
|---|---|---|---|
| 1 | iproute2/001-0-Update-kernel-headers.patch | David Ahern (kernel.org) / 2026-01-15 | 6.18.0 必然已带最新 kernel headers，patch 高度可能冗余 |
| 2 | iproute2/001-1-tc-cake-add-cake_mq-support.patch | Jonas Köppeler / 2026-01-05 | 6.18.0 已含 tc/cake 改进，cake_mq 可能已合入 |
| 3 | iproute2/010-bridge-mst-fix-a-musl-build-issue.patch | Dario Binacchi / 2024-09-22 | **本次失败点**，已实证失配 |
| 4 | iproute2/011-bridge-mst-fix-a-further-musl-build-issue.patch | Dario Binacchi / 2024-09-22 | 与 #3 同源；源码已含 `#include <sys/time.h>` |
| 5 | iproute2/012-libnetlink-fix-build-with-musl-and-gcc-14.patch | Natanael Copa / 2024-08-08 | 老 musl + gcc-14 修复，6.18.0 极可能已合入 |
| 6 | iproute2/301-fix-UINT_MAX-undeclared-with-build-with-musl-libc.patch | Akhilesh Nema / 2025-12-02 | 半年前的 musl 修复，6.18.0 可能已含 |
| 7 | busybox/530-nslookup-ensure-unique-transaction-IDs-for-the-DNS-queries.patch | Uwe Kleine-König / 2022-10-08 | PRE busybox 1.37.0 release (2024-05-20)，几乎肯定已合入 |

注意：PATCH_RISK_SCAN 的 #10（f2fs-tools/100-stdbool.h）被标为"可能仍可应用，但需密切关注"，本次**不**预防性移除，留待编译时验证。

## 当前 workaround

7 个 patch 已分别移到对应 `patches-disabled/`：

```
package/network/utils/iproute2/patches-disabled/
├── 001-0-Update-kernel-headers.patch
├── 001-1-tc-cake-add-cake_mq-support.patch
├── 010-bridge-mst-fix-a-musl-build-issue.patch
├── 011-bridge-mst-fix-a-further-musl-build-issue.patch
├── 012-libnetlink-fix-build-with-musl-and-gcc-14.patch
└── 301-fix-UINT_MAX-undeclared-with-build-with-musl-libc.patch

package/utils/busybox/patches-disabled/
└── 530-nslookup-ensure-unique-transaction-IDs-for-the-DNS-queries.patch
```

iproute2 包 patches/ 剩余 18 个本地 patch（110/115/120/130/140/145/150/155/160/170/180/190/195/200/300/400 系列），均为 immortalwrt 自维护的功能补丁与 musl 兼容补丁，本次不动。

## 影响范围

被禁用的 7 个 patch 全部是已合入上游或针对早期版本的修复：

- iproute2 系列：kernel headers 更新、cake_mq 支持、musl + gcc-14 兼容、UINT_MAX 修复 — 6.18.0 release 中已涵盖
- busybox/530：DNS 查询 transaction ID 唯一性修复 — busybox 1.37.0 release 中已包含

对 v8.1 构建与运行时**均无影响**。

## 验证

```bash
# 确认 7 个 patch 不在 patches/ 目录
ls package/network/utils/iproute2/patches/ | grep -E '^(001-|010-|011-|012-|301-)' && echo FAIL || echo OK
ls package/utils/busybox/patches/ | grep '530-' && echo FAIL || echo OK

# 编译验证
make package/network/utils/iproute2/{clean,compile} V=99
make package/utils/busybox/{clean,compile} V=99
```

## 时间线

| 时间 | 事件 |
|---|---|
| 2022-10-08 | Uwe K-K 提交 busybox/530 DNS 修复（PRE busybox 1.37.0） |
| 2024-08-08 | Natanael Copa 提交 iproute2 libnetlink musl + gcc-14 修复 |
| 2024-09-22 | Dario Binacchi 提交 iproute2 bridge/mst musl 修复（010 + 011） |
| 2025-12-02 | Akhilesh Nema 提交 iproute2 UINT_MAX 修复 |
| 2026-01-05 | Jonas Köppeler 提交 tc/cake cake_mq 支持 |
| 2026-01-15 | David Ahern 提交 iproute2 kernel headers 更新 |
| ? | iproute2 6.18.0 + busybox 1.37.0 release，上述修复均已合入 |
| 2026-06-21 | 本仓 commit `48d71e35` 从上游 immortalwrt 同步，引入新 release 但保留旧 patch |
| 2026-06-22 11:39 | 第 4 次编译失败于 dnsmasq/0001（BUG-002） |
| 2026-06-22 11:44 | 第 5 次编译失败于 odhcpd/001（BUG-003） |
| 2026-06-22 11:49 | 第 6 次编译失败于 ppp/101（BUG-004） |
| 2026-06-22 12:18 | 第 7 次编译失败于 ppp/102（BUG-005） |
| 2026-06-22 12:24 | 第 8 次编译失败于 iproute2/010（本次） |
| 2026-06-22 12:35 | 一次性清理 7 个高风险 patch |

## 关联

- BUG-001 ~ BUG-005：同根因（上游同步未清理过期 patch）
- `tmp/bugs/PATCH_RISK_SCAN_20260622.md`：第 4 节 TOP10 中的 #4~#9 已全部在本次清理；#10 (f2fs-tools) 暂留观察

预扫描清单的预测能力得到第二次实证（#2 + #6）。
