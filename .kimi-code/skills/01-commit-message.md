---
description: 任何 git commit 前核对 message 类型前缀、scope、可用描述。
type: inline
whenToUse: 即将执行 git commit / git commit -m / git commit --amend 时（任何场景）。
---

按以下顺序核对 message：

1. **类型前缀**必须是以下之一：
   - `docs:` 文档改动
   - `fix:` 代码修复
   - `tmp:` 工作区临时记录（只在 `tmp/vX.Y-work` 或 `tmp/ai-sessions/` 使用，不进 `main`）
   - 阶段前缀（如 `v9.x:`）— 设备适配、target 配置、文档整理等阶段性内容

2. **AI 会话归档**（`tmp/ai-sessions/CONTEXT-*.md`）写入 `tmp/ai-sessions/` 后，默认提交到 `tmp/vX.Y-work` 分支；用户明确要求不提交时才只保留在工作区。

3. **代码变更**：commit message 引用相关文件路径或主题。

4. **删除性 commit 的 4 字段**（删除 / 废弃 / 重命名 / 迁移意图的 commit 必含）：
   - 时间（YYYY-MM-DD）
   - 原因
   - 影响（受影响文件 / 下游引用）
   - 备份位置（备份 tar 路径）

5. **这些描述需要改写**：
   - `update`（含义模糊）
   - `chore: cleanup`（写出清的什么）
   - `docs: backup at X% context`（用 `docs(ai-sessions):` 加事实）
   - 末尾「依据：用户『xxx』」格式
   - 自造的字母+数字代号（详见 docs/01-rules.md 第 7.2 节）
   - 仪式型（formulaic）词（详见 docs/01-rules.md 第 7.1 节）

6. **分支约束**：
   - `main` = 主分支，只放经用户确认的提交
   - AI 过程记录、CONTEXT、日记类内容写入 `tmp/ai-sessions/`，默认提交到 `tmp/vX.Y-work` 分支，不进 `main`
   - `main` 只接收上游变更同步；本地改动不计划合入 `main`（单人仓库、单设备适配，无合入管理需要，详见 docs/01-rules.md 第 5.2 节）
   - **不 merge `tmp/vX.Y-work` 进 `main`**，保持 `main` 线性
   - 破坏性操作前成功执行 `bash backup-repo.sh`（详见 docs/02-engineering.md 第 1.4 节）
   - 只从 origin 拉取，不向 origin 推送（详见 docs/02-engineering.md 第 1.3 节）

不确定该用哪种类型时先暂停并询问用户，确认后再写 commit。
