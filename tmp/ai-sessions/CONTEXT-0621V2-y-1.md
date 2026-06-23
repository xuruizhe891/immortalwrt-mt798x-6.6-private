# 0621V2 重建上下文 #1

> 仓库：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`
> 创建时间：2026-06-21
> 基石仓库：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0613-kimicode-snaoshots`
> 基线 commit：`1301e9b8a18b4a73079924c794f3b69b583a5647`
> 当前工作状态 tip：`baf65f562b`

## 重建原则

- 以 `0613-snaoshots` 为真实工作基石，不从旧仓库整体迁移任何提交。
- 基于 `1301e9b8a...` 手工重新整理所有内容成干净提交。
- `main` 严格线性，无 merge、无 AI 过程记录。
- `archive/*` 只读，`tmp/*` 为 AI 工作区。

## 当前已完成的初始化

- [x] 从 `0613-snaoshots` 克隆 `0621V2`
- [x] `origin` remote 改为 `/mnt/sda2/home/rz/mt798x-6.6-mtwifi-new`
- [x] 创建 `main` 分支（从基线 `1301e9b8a...`）
- [x] 创建 archive 分支：`archive/v7.3-work` ~ `archive/v8.0-work`
- [x] 创建 `tmp/v8.1-work` 分支（从 `baf65f562b`）
- [x] 修改 `.gitignore`，允许 `tmp/ai-sessions/`、`tmp/process-logs/`、`tmp/snapshots/` 被跟踪
- [x] 创建本 CONTEXT 文件

## 分支清单

| 分支 | 起点 | 用途 |
|---|---|---|
| `main` | `1301e9b8a...` | 规范主干 |
| `archive/v7.3-work` | `526bde55` | v7.3 历史档案 |
| `archive/v7.4-work` | `dc773b8a` | v7.4 历史档案 |
| `archive/v7.5-work` | `09aac2f1` | v7.5 历史档案 |
| `archive/v7.6-work` | `d6825fcb` | v7.6 历史档案 |
| `archive/v8.0-work` | `1c5d5994` | v8.0 历史档案 |
| `tmp/v8.1-work` | `baf65f56` | AI 当前工作区 |

## 下一步

分析 `0613-snaoshots` 从基线到 `baf65f562b` 的 91 个本地提交，按主题分类，然后逐步重写进 `main`。
