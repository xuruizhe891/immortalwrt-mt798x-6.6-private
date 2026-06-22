# BUG-004: ppp 2.5.2 的 crypto-fix-without-openssl patch 已被上游合入，patch 冗余

> 分类: 编译失败 / patch 冗余
> 发现于: 2026-06-22 v8.1 编译第 5 次（BUG-001/002/003 修复后随即出现的下一个失败点）
> 状态: workaround 已应用
> 标签: `ppp` `patch` `upgrade-regression` `obsolete-patch`
> Patch 归属: **别人写的**（Shiji Yang <yangshiji66@outlook.com>, immortalwrt 维护者，2024-10-04），仅移出构建流程

## 症状

`make -j1 V=99` 编译到 `package/network/services/ppp` 时失败：

```
Applying 101-pppd-crypto-fix-build-without-openssl.patch
patching file pppd/crypto.c
Hunk #1 succeeded at 199 (offset 0 lines).
Hunk #2 succeeded at 215 (offset 0 lines).
Hunk #3 FAILED at 226.
3 out of 3 hunks failed
ERROR: package/network/services/ppp failed to build (build variant: default).
```

## 根因

ppp 2.5.2 tarball 中 `pppd/crypto.c` 已经原生包含了 patch 想加的 `#ifdef PPP_WITH_OPENSSL` 保护宏。本地验证（行 195-240）：

```c
int PPP_crypto_init()
{
    int retval = 0;

#ifdef PPP_WITH_OPENSSL          <-- 已存在
#if OPENSSL_VERSION_NUMBER >= 0x30000000L
    g_crypto_ctx.legacy = ...
#endif
#endif                            <-- 已存在
    retval = 1;
done:
    return retval;
}

int PPP_crypto_deinit()
{
#ifdef PPP_WITH_OPENSSL          <-- 已存在
#if OPENSSL_VERSION_NUMBER >= 0x30000000L
    ...
```

Shiji Yang 在 2024-10-04 给 ppp 主线提交的这个修复已经被合入 ppp 2.5.2 release。本仓 commit `48d71e35`（2026-06-21 从上游 immortalwrt 同步）保留了这个旧 patch，于是 patch 在 hunk #3 处失配。

## 当前 workaround

patch 已移出构建目录：

```
package/network/services/ppp/patches-disabled/
└── 101-pppd-crypto-fix-build-without-openssl.patch
```

`patches/` 目录保留其他 19 个 patch（编号 000/001/102/103/105/204/207/208/310/321/340/400/401/404/405/500/501/502/512），都是 ppp 包正常需要的本地与上游补丁。

## 影响范围

被禁用的 patch 是给 ppp 没启用 openssl 时的编译保护。本仓 ppp 2.5.2 tarball 已经原生具备该保护，禁用后**对构建与运行时零影响**。

## 修复方向（未来）

- **方向 1**（推荐）：等上游 immortalwrt 自己清理该冗余 patch（已合入上游的 patch 应在 tarball 升级时删除）
- **方向 2**：保持现状（patches-disabled/ 长期保留），每次跟进上游 sync 时复核

## 验证

```bash
# 确认 patch 不在 patches/ 目录
ls package/network/services/ppp/patches/ | grep '101-pppd-crypto' && echo "FAIL" || echo "OK"

# 编译验证
make package/network/services/ppp/{clean,compile} V=99
```

## 时间线

| 时间 | 事件 |
|---|---|
| 2024-10-04 | Shiji Yang 给 ppp 主线提交 crypto-fix patch |
| ?          | ppp 主线合入该修复并发布 2.5.2 release |
| 2026-06-21 | 本仓 commit `48d71e35` 从上游 immortalwrt 同步，引入 ppp 2.5.2 但保留了旧 patch |
| 2026-06-22 11:50 | v8.1 第 5 次编译失败于 101 patch |
| 2026-06-22 11:52 | 确认根因并修复：patch 移出 patches/ 目录 |

## 关联

- BUG-001：libpcap 1.10.6 同类问题
- BUG-002：dnsmasq 2.91 同类问题
- BUG-003：odhcpd 2026.03.16 同类问题

四者共同根因：**上游 immortalwrt commit `48d71e35` 在同步 d5d79b7c 时统一升级了多个网络服务包的 tarball 版本，但未同步清理 `patches/` 目录中已被上游合入或不再适用的旧 patch**。

如后续编译还出现同模式失败，按同一手法处理（移到 `patches-disabled/` + 写 BUG-XXX）。
