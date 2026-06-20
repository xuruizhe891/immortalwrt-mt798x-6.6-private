# 工程工作流

> 本文件描述 `0621V2` 的双轨隔离工作流。

---

## 1. 双轨周期

`0621V2` 采用双轨隔离架构：

| 轨道 | 分支 | 状态 | 内容 |
|---|---|---|---|
| 规范主干 | `main` | 干净、线性、只读（对 AI） | 经确认的提交 |
| AI 工作区 | `tmp/v8.1-work` | 可混乱、可实验 | 过程记录、上下文、临时改动 |
| 历史档案 | `archive/vX.Y-work` | 只读 | 旧阶段完整历史 |

周期：`tmp/v8.1-work` 工作 → 清理 → 提取到 `main` → 归档到 `archive/v8.1-work` → 开始 `tmp/v8.2-work`。

这是使用 `0613-snaoshots` 重建 `0621V2` 的核心工作方式：阶段开始时从 `main` 切出；阶段结束时清理上下文 → 把干净内容提取到 `main` → 删除或归档 `tmp/vX.Y-work`。

## 2. 工作区目录

| 目录 | 用途 |
|---|---|
| `tmp/ai-sessions/` | AI 会话上下文、方案、分析报告 |
| `tmp/process-logs/` | 过程日志 |
| `tmp/snapshots/` | 临时快照 |

这些目录在 `tmp/vX.Y-work` 跟踪，不进入 `main`。

## 3. 提交到 main 的流程

1. 在 `tmp/v8.1-work` 完成实验和整理。
2. 用户确认后，把干净改动拆分为独立提交进入 `main`。
3. 每个提交必须有明确目的和正确前缀。

## 4. 阶段结束（封盘）

1. 把 `tmp/ai-sessions/` 中有价值的内容归档到 `archive/vX.Y-work` 或更新到 `docs/`。
2. 删除无价值的临时文件。
3. 可选：删除 `tmp/v8.1-work` 或保留为只读档案。
4. 从 `main` 切出新的 `tmp/v8.2-work`，开始下一阶段。

## 5. 上游更新

- `origin` 指向本地 `mt798x-6.6-mtwifi-new`，是单向 pull-only remote。
- 上游更新在 `tmp/v8.1-work` 上 rebase 或 merge，解决冲突后再提取到 `main`。
-  never push origin。
