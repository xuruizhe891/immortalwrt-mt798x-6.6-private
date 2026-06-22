# BUG-003: odhcpd 2026.03.16 升级后 RFC 9096 兼容 patch 失配

> 分类: 编译失败 / patch 失配
> 发现于: 2026-06-22 v8.1 编译第 4 次（BUG-001、BUG-002 修复后下一个失败点）
> 状态: workaround 已应用
> 标签: `odhcpd` `patch` `upgrade-regression`
> Patch 归属: **别人写的**（Aviana Cruz <gwencroft@proton.me>，2023-09-16），仅移出构建流程，不修改 patch 文件本身

## 症状

`make -j1 V=99` 编译到 `package/network/services/odhcpd` 时失败：

```
Applying 001-odhcpd-RFC-9096-compliance.patch
patching file README
Hunk #1 FAILED at 79.
Hunk #2 FAILED at 91.
Hunk #3 FAILED at 134.
Hunk #4 FAILED at 144.
Hunk #5 FAILED at 215.
Hunk #6 FAILED at 647.
Hunk #7 FAILED at 979.
patching file src/config.c
Hunk #1 FAILED at 120.
Hunk #2 FAILED at 1037.
... (共 4 个源文件全部 Hunk 失败)
ERROR: package/network/services/odhcpd failed to build (build variant: ipv6only).
```

## 根因

本仓在 commit `48d71e35`（2026-06-21）从上游 immortalwrt 同步时，把 odhcpd 升级到 `odhcpd-2026.03.16~edf2e523`（基于该日期 git 快照）。但同包内的 `001-odhcpd-RFC-9096-compliance.patch` 是 Aviana Cruz 在 **2023-09-16** 提交的旧 patch，针对当时的 README / src/config.c / src/dhcpv6-ia.c / src/odhcpd.h / src/router.c 多文件做改动。

到了 2026.03.16 这份 odhcpd 快照，5 个源文件的内容都已经被上游主线大幅重构，patch 中所有 hunk 引用的上下文匹配位置（README:79/91/134/144/215/647/979 等共 18+ 处）相对于新源码已不一致。

合理推测（未在 odhcpd 主线核实）：RFC 9096 兼容（即可配置 `max_preferred_lifetime` / `max_valid_lifetime` / 默认 `ra_lifetime=2700` 等）可能已在 2026.03.16 之前合入 odhcpd 主线，导致 patch 冗余；也可能上游 odhcpd 走了不同方向，让 patch 永远不会再适用。

无论哪种情况，**本仓 immortalwrt 在升级 odhcpd tarball 时未同步处理这个旧 patch**，与 BUG-001 / BUG-002 完全相同模板。

## 当前 workaround

patch 已移出构建目录（保留以备追溯）：

```
package/network/services/odhcpd/patches-disabled/
└── 001-odhcpd-RFC-9096-compliance.patch
```

`patches/` 目录现在为空。

## 影响范围

被禁用 patch 的功能：

- 在 odhcpd 中新增 `max_preferred_lifetime` / `max_valid_lifetime` 上限配置项
- 把默认 `ra_lifetime` 从 1800 调到 2700（更符合 RFC 9096）
- 移除 `ra_useleasetime` 选项

TL-7DR7230 v2 当前 v8.1 阶段以 wifi / 路由可用为优先目标，IPv6 RA 行为按 odhcpd 2026.03.16 默认值即可。该 patch 禁用**对 v8.1 功能验证零影响**。如果未来用户对 RA / DHCPv6 lifetime 有 RFC 9096 合规要求，再单独处理。

## 修复方向（未来）

- **方向 1**（推荐）：等上游 immortalwrt 自己清理该过期 patch 或重写为对 2026.03.16 odhcpd 适用的版本，届时 cherry-pick
- **方向 2**：核实 odhcpd 主线 2026.03.16 是否已经原生支持 RFC 9096（如已支持，本仓可永久删除该 patch；如未支持但功能重要，则需重写 patch）
- **方向 3**：保持现状（patches-disabled/ 长期保留），每次同步上游时复核

## 验证

```bash
# 确认 patches/ 目录不再含该 patch
ls package/network/services/odhcpd/patches/ 2>/dev/null
# 应输出空（odhcpd 当前没有其他 patch）

# 编译验证
make package/network/services/odhcpd/{clean,compile} V=99
```

## 时间线

| 时间 | 事件 |
|---|---|
| 2023-09-16 | Aviana Cruz 提交 RFC 9096 兼容 patch（针对当时 odhcpd 主线） |
| ?          | 上游 odhcpd 主线在 2026.03.16 之前发生大规模重构 |
| 2026-03-16 | odhcpd commit edf2e523 快照（本仓 tarball 来源） |
| 2026-06-21 | 本仓 commit `48d71e35` 从上游 immortalwrt 同步，引入 odhcpd 2026.03.16 但保留了旧 patch |
| 2026-06-22 11:46 | v8.1 第 4 次编译失败于该 patch |
| 2026-06-22 11:50 | 确认根因并修复：patch 移出 patches/ 目录 |

## 关联

- BUG-001：libpcap 1.10.6 同类问题（patch 跟不上 upstream tarball 升级）
- BUG-002：dnsmasq 2.91 同类问题（升级后旧预备性 patch 冗余）

三者根因相同模板：**上游 immortalwrt 升级了某包的 tarball 版本，但 `patches/` 目录里给旧版本写的 patch 没跟着删/重做**。这是上游 immortalwrt commit `48d71e35` 同步引入的系统性问题——本仓应警惕后续还会出现同类 patch 失败，按同一手法处理（移到 `patches-disabled/`）并在 BUG-XXX 系列里继续记录。
