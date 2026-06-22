# BUG-002: dnsmasq 2.91 升级后 0001/0002/0003 三个预备性 patch 全部失效

> 分类: 编译失败 / patch 冗余
> 发现于: 2026-06-22 v8.1 编译第 3 次（BUG-001 修复后随即出现的下一个失败点）
> 状态: workaround 已应用
> 标签: `dnsmasq` `patch` `upgrade-regression` `obsolete-patches`
> Patch 归属: **别人写的**（Simon Kelley = dnsmasq 维护者；renmingshuai@huawei.com），不动 patch 内容，仅移出构建流程

## 症状

`make -j1 V=99` 编译到 `package/network/services/dnsmasq` 时失败：

```
Applying 0001-Fix-spurious-resource-limit-exceeded-messages.patch
patching file CHANGELOG
Hunk #1 FAILED at 1.
1 out of 1 hunk FAILED -- saving rejects to file CHANGELOG.rej
patching file src/forward.c
Hunk #1 FAILED at 937.
1 out of 1 hunk FAILED -- saving rejects to file src/forward.c.rej
ERROR: package/network/services/dnsmasq failed to build (build variant: full).
```

## 根因

`0001/0002/0003` 三个 patch 是上游 immortalwrt 在 dnsmasq **2.90** 时代为打包加上的预备性修复（从 dnsmasq git 主线 cherry-pick）。当 dnsmasq 升级到 **2.91** 后：

- **0001-Fix-spurious-resource-limit-exceeded-messages.patch**（作者 Simon Kelley, 2024-02-19）
  - 2.91 CHANGELOG 第一项正是 *"Fix spurious 'resource limit exceeded messages'"*
  - **已合入 upstream 2.91**，patch 完全冗余
- **0002-PATCH-Fix-error-introduced-in-51471cafa5a4fa44d6fe49.patch**（作者 renmingshuai@huawei.com, 2024-02-21）
  - 在 `dnssec.c:1547` 把 `return 0` 改成 `return DNSSEC_FAIL_BADPACKET`
  - 2.91 的 `dnssec.c` 已重构相关枚举，**实现等价于 patch 目标**
- **0003-Handle-DS-queries-to-auth-zones.patch**（作者 Simon Kelley, 2025-01-17, "Origin: upstream, v2.91test8"）
  - patch 自己的 metadata 就声明 *"upstream, v2.91test8"*
  - **已合入 upstream 2.91**

三个 patch 都因为升级到 2.91 后变成无用修改，且 hunk 上下文相对于新源码已不匹配，patch 阶段直接失败。

## 当前 workaround

三个 patch 已移出构建目录（保留文件以备日后追溯）：

```
package/network/services/dnsmasq/patches-disabled/
├── 0001-Fix-spurious-resource-limit-exceeded-messages.patch
├── 0002-PATCH-Fix-error-introduced-in-51471cafa5a4fa44d6fe49.patch
└── 0003-Handle-DS-queries-to-auth-zones.patch
```

`patches/` 目录保留的（必须留）：

```
package/network/services/dnsmasq/patches/
├── 001-CVE-2026-2291.patch           # 必留，针对 2.91 的 CVE 安全修复
├── 002-CVE-2026-4890.dnsmasq-2.91.patch
├── 003-CVE-2026-4891.patch
├── 004-CVE-2026-4892.patch
├── 005-CVE-2026-4893.patch
├── 006-CVE-2026-5172.patch
├── 100-remove-old-runtime-kernel-support.patch    # 本仓本地补丁
└── 200-ubus_dns.patch                              # 本仓本地补丁
```

## 影响范围

三个被禁的 patch 都是 2.91 release 时已合入的修复，2.91 本身已经具备这些修复。**禁用后对功能零影响**。

## 修复方向（未来）

- **方向 1**（推荐）：等上游 immortalwrt 仓库自己清掉这三个过期 patch（即给出一个 commit `dnsmasq: drop obsolete 2.90 prep patches`），届时 cherry-pick 即可
- **方向 2**：现在就主动给上游提 PR 删除这三个 patch（仅当我们决定参与上游维护时才做）
- **方向 3**：保持现状（patches-disabled/ 长期保留），每次跟进上游 sync 时再核对

## 验证

```bash
# 确认三个 patch 不在 patches/ 目录
ls package/network/services/dnsmasq/patches/ | grep -E '^000[123]-' && echo "FAIL: 还在" || echo "OK"

# 验证 2.91 已包含 0001 修复
tar -xJf dl/dnsmasq-2.91.tar.xz -C /tmp/ && \
  head -3 /tmp/dnsmasq-2.91/CHANGELOG
# 应输出：
#   version 2.91
#       Fix spurious "resource limit exceeded messages". ...

# 编译验证
make package/network/services/dnsmasq/{clean,compile} V=99
```

## 时间线

| 时间 | 事件 |
|---|---|
| 2024-02-19 | 上游 dnsmasq 主线 fix 1ed783b8（资源限制日志） |
| 2024-02-21 | renmingshuai 提 fix ccff85ad（dnssec.c） |
| 2025-01-17 | dnsmasq 主线 fix 8ce27433（DS query auth zones） |
| ?          | dnsmasq 2.91 release，三个 fix 都合入 |
| ?          | 上游 immortalwrt 升级 dnsmasq 至 2.91，但三个 prep patch 没删 |
| 2026-06-22 11:35 | v8.1 第 3 次编译失败于 0001 patch |
| 2026-06-22 11:42 | 确认根因并修复：三个 patch 移出 patches/ 目录 |

## 关联

- BUG-001：libpcap 1.10.6 同类问题（patch 跟不上 upstream tarball 升级）

两者根因相同模板：**上游 immortalwrt 升级了某包的 tarball 版本，但 `patches/` 目录里给旧版本写的 patch 没跟着删/重做**。后续如果还遇到第三、第四个同类 patch 失败，按同一手法处理（移到 `patches-disabled/`）并在本 BUG-XXX 系列里继续记录。
