# 工程工作流

> 本文件描述 `0621V2` 的 Git（分布式版本控制工具）管理模式、双轨隔离工作流、会话上下文（CONTEXT）/日志规则和上游同步规则。

---

## 1. Git（分布式版本控制工具）管理模式

### 1.1 分支模型

`0621V2` 使用双轨隔离分支模型：

| 分支 | 用途 | 规则 |
|---|---|---|
| `main` | 主分支 | 严格线性，只放经用户确认的干净提交；AI 只读 |
| `archive/vX.Y-work` | 历史档案 | 只读，保留旧阶段完整历史 |
| `tmp/vX.Y-work` | AI 工作区 | 可自由实验，结果可丢弃 |

周期：`tmp/v8.1-work` 工作 → 清理 → 提取到 `main` → 归档到 `archive/v8.1-work` → 开始 `tmp/v8.2-work`。

### 1.2 提交规范

**前缀**：

- `v8.1: <description>` — 设备适配、target（目标平台）配置、文档整理等阶段性内容
- `fix: <description>` — 代码修复
- `docs: <description>` — 文档改动
- `tmp: <description>` — 工作区临时记录（只在 `tmp/vX.Y-work` 使用，不进 `main`）

**要求**：

- 每个提交单一目的
- `main` 保持线性，使用 rebase 或 cherry-pick 整合改动
- 过程记录、CONTEXT、日记类内容只留在 `tmp/ai-sessions/` 或 `tmp/vX.Y-work`，`main` 只接收代码、配置和用户确认的文档改动
- 删除/废弃/重命名/迁移类 commit 必须说明时间、原因、影响、备份位置

### 1.3 上游远端（remote）

- `origin = https://github.com/padavanonly/immortalwrt-mt798x-6.6.git`
- `origin` 是**单向仅拉取（pull-only）**，AI 只从上游拉取，不向 origin 推送
- 上游分支：`mt798x-mt799x-6.6-mtwifi`

### 1.4 破坏性操作前快照

执行以下操作前，必须创建 `wip/pre-<topic>-<timestamp>` 标签：

- `git reset --hard`
- `git rebase`
- `git branch -D`
- `git push --force`
- `rm -rf` 仓库内目录
- 修改 `.dts` / `.dtsi` / `.config` / Kconfig
- 删除或重命名 5 个以上源码文件

标签格式：`wip/pre-<主题>-YYYYMMDD-HHMMSS`，例如 `wip/pre-upstream-sync-20260621-120000`。

---

## 2. AI 工作区与写入权限

### 2.1 可写区域

AI 可以写入：

- `tmp/ai-sessions/` — 会话上下文
- `tmp/process-logs/` — 过程日志
- `tmp/snapshots/` — 临时快照
- `tmp/vX.Y-work` 分支上的任何位置

### 2.2 受限区域

写入 `main` 或 `archive/*` 前必须得到用户**明确授权**。

`main` 只写入这些内容：

- 用户确认的代码/配置改动
- 用户确认的文档改动
- 单一目的的独立提交

以下内容只留在工作区或 `tmp/vX.Y-work`：

- AI 过程记录
- CONTEXT
- 日记类内容
- 多主题混合提交

### 2.3 工作区目录

| 目录 | 用途 |
|---|---|
| `tmp/ai-sessions/` | AI 会话上下文、方案、分析报告 |
| `tmp/process-logs/` | 过程日志 |
| `tmp/snapshots/` | 临时快照 |

这些目录在 `tmp/vX.Y-work` 跟踪。当前阶段工作区为 `tmp/v8.1-work`；未提交文件可保留在 `tmp/ai-sessions/`。

---

## 3. 会话上下文（CONTEXT）与日志规则

### 3.1 什么时候写会话上下文（CONTEXT）

- 上下文压缩前
- 长任务分段完成时
- 用户要求备份时
- 会话结束前
- 做破坏性操作前
- 派 2 个以上子 agent 前

### 3.2 写在哪里

- 位置：`tmp/ai-sessions/`
- 命名：`CONTEXT-YYYYMMDD-N.md`，N 是当天第 N 份
- 会话结束（session-end）备份：`CONTEXT-YYYYMMDD-N-session-end.md`

### 3.3 写什么

- 当前目标和阶段
- 关键状态（分支、HEAD、远端（remote））
- 已完成的步骤
- 待处理事项
- 用户明确的重要决策

### 3.4 不写什么

- 用户情绪、主观抱怨、无信息量的感叹
- 无意义的流水账
- 已经过时或随时会变的临时猜测

### 3.5 阶段结束处理

- 需要保留的内容归档到 `archive/vX.Y-work` 或合并到 `docs/`
- 不需要的内容直接删除
- 临时 CONTEXT 保留在工作区

---

## 4. 提交（commit）到 main 的流程

1. 在 `tmp/ai-sessions/` 或当前 `tmp/vX.Y-work` 完成整理。
2. 用户确认后，把干净改动拆分为独立提交。
3. 每个提交必须有明确目的和正确前缀。
4. 提交前调用 `Skill(skill="01-commit-message")` 核对 message。

---

## 5. 上游更新流程

1. 调用 `Skill(skill="08-upstream-pull-only")`。
2. 创建标签：`git tag wip/pre-upstream-merge-YYYYMMDD-HHMMSS HEAD`。
3. `git fetch origin mt798x-mt799x-6.6-mtwifi`。
4. 查看上游新提交：`git log --oneline HEAD..origin/mt798x-mt799x-6.6-mtwifi`。
5. 查看差异文件：`git diff --name-only HEAD origin/mt798x-mt799x-6.6-mtwifi`。
6. 将差异清单提供给用户，并标出受保护文件。
7. 用户确认后，在 `tmp/ai-sessions/` 工作区或当前 `tmp/vX.Y-work` 上合并（merge）或变基（rebase）。
8. 解决冲突后验证受保护文件没被覆盖。
9. 把需要进 `main` 的改动整理成干净提交。

---

## 6. 受保护文件清单

上游同步时，以下文件需要特别保护，改动前需用户确认：

- `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr*.dts*`
- `target/linux/mediatek/filogic_a73/target.mk`
- `target/linux/mediatek/filogic_a73/config-6.6`
- `target/linux/mediatek/image/filogic_a73.mk`
- `target/linux/mediatek/filogic_a73/base-files/etc/board.d/01_leds`
- `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network`
- `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`
- `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p`
- `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init`
- `package/mtk/drivers/mt_wifi7/src/m_wifi/chip/mt7992/mt7992.c`
- `package/base-files/files/etc/shadow`
- `include/version.mk`
- `.config`
- `configs/tl-7dr7230-v2.config`
