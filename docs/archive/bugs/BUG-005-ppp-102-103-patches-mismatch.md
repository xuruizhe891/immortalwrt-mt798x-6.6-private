# BUG-005: ppp 2.5.2 的 102/103 两个上游 fix patch 已被合入，patch 失配

> 分类: 编译失败 / patch 失配 + patch 冗余
> 发现于: 2026-06-22 v8.1 编译第 6 次（BUG-001 ~ BUG-004 修复后再次出现的失败点）
> 状态: workaround 已应用
> 标签: `ppp` `patch` `upgrade-regression` `obsolete-patch`
> Patch 归属: **别人写的**（Shiji Yang <yangshiji66@outlook.com>, immortalwrt 维护者；Tan Zien），仅移出构建流程
> 关联: BUG-004（同包 ppp 2.5.2，101 patch）；PATCH_RISK_SCAN 中的 #2 与 #3，预扫描判定已被本次失败验证

## 症状

`make -j1 V=99` 编译到 `package/network/services/ppp` 时失败：

```
Applying 102-pppd-make-pid-directory-before-create-the-pid-file.patch
patching file pppd/main.c
Hunk #1 FAILED at 921.
1 out of 1 hunk FAILED -- saving rejects to file pppd/main.c.rej
ERROR: package/network/services/ppp failed to build (build variant: default).
```

## 根因

ppp 2.5.2 tarball 中 `pppd/main.c` 已经原生包含了 patch 想加的 `mkdir_recursive(PPP_PATH_VARRUN)` 调用，且上游采用的写法是无条件直接调用，等价于该 patch 试图加的 `#ifndef PPP_WITH_TDB` 包裹（两种实现的运行时行为一致）。本地验证（main.c 第 919-924 行）：

```c
static void
create_pidfile(int pid)
{
    FILE *pidfile;

    mkdir_recursive(PPP_PATH_VARRUN);     // 已存在
    slprintf(pidfilename, sizeof(pidfilename), "%s/%s.pid",
```

103 patch（GCC-14 build fix）情况类似：它想把 `#include <stdio.h>` 从 `#ifdef UNIT_TEST` 块内移到文件顶部，但 ppp 2.5.2 上游已经做了这个移动，103 patch 期望的 hunk 上下文不再匹配。

两个 patch 都是 2024-10 写的，针对 ppp 2.5.2 release（2024-12-31）前的主线快照。release 发布后上游已合入这些修复，本仓的旧 patch 自然失效。

## 当前 workaround

两个 patch 已移到 `patches-disabled/`：

```
package/network/services/ppp/patches-disabled/
├── 101-pppd-crypto-fix-build-without-openssl.patch      ← BUG-004 移入
├── 102-pppd-make-pid-directory-before-create-the-pid-file.patch  ← 本次
└── 103-pppd-crypto-fix-gcc-14-build.patch               ← 本次
```

ppp 包剩余 17 个本地 patch（000/001/105/204/207/208/310/321/340/400/401/404/405/500/501/502/512），均与 ppp 包正常配套，无需调整。

## 影响范围

两个被禁用 patch 的功能：

- **102**：保护 pid 文件目录在创建 pid 文件前先 mkdir（ppp 2.5.2 已无条件做这件事，禁用无影响）
- **103**：GCC-14 构建兼容（ppp 2.5.2 已原生处理，禁用无影响）

对 v8.1 构建与运行时**均无影响**。

## 修复方向（未来）

- **方向 1**（推荐）：等上游 immortalwrt 自身清理这两个冗余 patch
- **方向 2**：保持现状（patches-disabled/ 长期保留）

## 验证

```bash
# 确认两个 patch 不在 patches/ 目录
ls package/network/services/ppp/patches/ | grep -E '^10[23]' && echo FAIL || echo OK

# 编译验证
make package/network/services/ppp/{clean,compile} V=99
```

## 时间线

| 时间 | 事件 |
|---|---|
| 2024-10-01 | Tan Zien 提交 GCC-14 build fix（对应 103 patch） |
| 2024-10-04 | Shiji Yang 提交 pid-directory 修复（对应 102 patch） |
| 2024-12-31 | ppp 2.5.2 release，两个 fix 都合入 |
| 2026-06-21 | 本仓 commit `48d71e35` 从上游 immortalwrt 同步，引入 ppp 2.5.2 但保留旧 patch |
| 2026-06-22 11:33 | 第 5 次编译失败于 101 patch（BUG-004 处理） |
| 2026-06-22 12:17 | 第 6 次编译失败于 102 patch |
| 2026-06-22 12:23 | 确认根因并修复：102/103 patch 一同移出 patches/ 目录 |

## 关联

- BUG-001 / BUG-002 / BUG-003 / BUG-004：四个同类型同根因失败（上游同步未清理过期 patch）
- `tmp/bugs/PATCH_RISK_SCAN_20260622.md` 第 4 节 TOP10 中的 #2、#3 已被本次失败验证准确预测

预扫描清单的预测能力得到一次实证，建议在下一次编译失败时优先参考清单 #4~#9（iproute2 系列 6 个、busybox/530）做定向核查。
