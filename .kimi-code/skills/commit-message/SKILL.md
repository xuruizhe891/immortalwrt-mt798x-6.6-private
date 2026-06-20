---
name: commit-message
description: 任何 git commit 前核对 message 类型前缀、scope、禁用描述。
type: inline
whenToUse: 即将执行 git commit / git commit -m / git commit --amend 时（任何场景）。
---

按以下顺序核对 message：

1. **类型前缀**必须是以下之一：
   - `feat:` 新功能 / `fix:` 修 bug / `refactor:` 重构 / `chore:` 杂务 / `tool:` 脚本工具
   - `docs:` 普通文档 / `docs(<scope>):` 带作用域；常见 scope：`ai-sessions` `rules` `eng`

2. **AI 会话归档**（写 `docs/archive/CONTEXT-*.md` 类档案）必用 `docs(ai-sessions): <核心事实>`。

3. **代码变更**：commit 之前先把变更追加进 `docs/03-changelog.md`，再一起 `git add`，commit message 引用相关文件路径或主题。

4. **删除性 commit 的 4 字段**（删除 / 废弃 / 重命名 / 迁移意图的 commit 必含）：
   - 时间（YYYY-MM-DD）
   - 原因
   - 影响（受影响文件 / 下游引用）
   - 备份位置（tag 名或 tar 路径）

5. **禁用描述**：
   - `update`（动词太空）
   - `chore: cleanup`（写出清的什么）
   - `docs: backup at X% context`（用 `docs(ai-sessions):` 加事实）
   - 末尾「依据：用户『xxx』」格式
   - 自造的字母+数字代号（详见 docs/01-rules.md §5 黑名单）
   - 禁用仪式型词（详见 docs/01-rules.md §2 第 5 条）

6. **分支约束**：
   - `mt798x-mt799x-6.6-mtwifi`（主线）= 纯净上游镜像，**永不提交**
   - 所有工作在 `draft/mt798x-local-work` 分支做
   - 需要试错时在 draft 分支上直接 commit（checkpoint），最终整理成 atomic commit 保留在 draft 上
   - **不 merge draft 进主线**，**不删 draft**
   - `local-device/tl-7dr7230-v2` = 设备适配 baseline（保留，tag `local/v1.0-baseline` 引用）
   - 高危操作前打 `wip/pre-<topic>-<timestamp>` tag
   - 永不 push origin（fork 是 pull-only，详见 `docs/04-upstream-sync.md`）

不确定该用哪种类型时停下问用户，不要为了写 commit 而写 commit。
