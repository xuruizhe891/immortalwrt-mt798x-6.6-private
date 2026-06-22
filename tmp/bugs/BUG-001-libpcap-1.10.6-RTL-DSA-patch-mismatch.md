# BUG-001: libpcap 1.10.6 upgrade broke RTL DSA patches 001/002

> 分类: 编译失败 / patch 失配
> 发现于: 2026-06-22 v8.1 编译第 2/3 次
> 状态: workaround 已应用，未向上游提交修复
> 标签: `libpcap` `dsa` `patch` `upgrade-regression`
> Patch 归属: **别人写的**（libpcap upstream contributors Luiz Angelo / Guy Harris），不动 patch 内容，仅移出构建流程

## 症状

`make -j1 V=99` 编译到 `package/libs/libpcap` 时失败：

```
Applying 001-Add-support-for-Realtek-Ethertype-DSA-data.patch
Hunk #1 FAILED at 5281.
1 out of 1 hunk FAILED -- saving rejects to file pcap-linux.c.rej
Patch failed!  Please fix 001-Add-support-for-Realtek-Ethertype-DSA-data.patch!
ERROR: package/libs/libpcap failed to build.
```

同理 `002-Linux-handle-other-DSA-tags.patch` 也在行 5267 处 FAILED。

## 根因

上游 immortalwrt-mt798x-6.6 仓库在 commit `7aeaa153`(2026-06-12, Author: Ivan Pavlov) 把 libpcap 从 **1.10.5 升级到 1.10.6**，但同包内的两个 RTL DSA patch（001/002）未同步更新。

1.10.6 中 `pcap-linux.c` 在 `iface_get_offload()` 之后增加了硬件时间戳支持代码（约 75 行），导致 `static struct dsa_proto` 所在代码段从 1.10.5 的第 5281 行附近被推移到第 5471 行附近。patch 引用的所有上下文匹配位置（context lines）相对于新源码全部偏移，无法定位修改点。

## 当前 workaround

两个 patch 已禁用（对 TL-7DR7230 v2 MTK DSA 无影响）：

```
package/libs/libpcap/patches-disabled/
├── 001-Add-support-for-Realtek-Ethertype-DSA-data.patch.disabled
└── 002-Linux-handle-other-DSA-tags.patch
```

移除方法：`mv package/libs/libpcap/patches/*.patch.disabled package/libs/libpcap/patches-disabled/`

## 受影响的包

- `package/libs/libpcap/patches/001-Add-support-for-Realtek-Ethertype-DSA-data.patch`（RTL4A/RTL8_4/RTL8_4T 标签支持）
- `package/libs/libpcap/patches/002-Linux-handle-other-DSA-tags.patch`（其他 DSA tag 批量识别）

## 影响范围

两个 patch 只给 tcpdump 增加 Realtek 交换芯片 DSA tag 解析能力。TL-7DR7230 v2 走 MTK DSA（`switch_753x.c`），两个 patch 禁掉后对 v8.1 固件功能**零影响**。

## 修复方向（未来）

- **方向 1**：重新生成 patch，使其上下文匹配位置与 1.10.6 的 `pcap-linux.c:5471` 附近代码对齐
- **方向 2**：回退 libpcap 到 1.10.5（如果有兼容性问题需要保留 RTL DSA 抓包能力）
- **方向 3**：等上游 immortalwrt 仓库发布 fix 后 cherry-pick

## 验证

```bash
# 确认两个 patch 不在 patches/ 目录
ls package/libs/libpcap/patches/
# 应输出：
# 100-no-openssl.patch  102-skip-manpages.patch  300-Add-support-for-B.A.T.M.A.N.-Advanced.patch

# 编译验证
make package/libs/libpcap/{clean,compile} V=99
```

## 时间线

| 时间 | 事件 |
|---|---|
| 2026-06-12 | `7aeaa153` libpcap: update to 1.10.6（上游 immortalwrt PR） |
| 2026-06-21 | `48d71e35` sync target and package with upstream（本仓同步） |
| 2026-06-22 10:35 | v8.1 第 1 次编译失败于 001 patch（单线程） |
| 2026-06-22 11:17 | v8.1 第 2 次编译失败于 002 patch（16 线程，因 patches/* 通配符吃 .disabled） |
| 2026-06-22 11:23 | 确认根因并修复：两个 patch 移出 patches/ 目录 |