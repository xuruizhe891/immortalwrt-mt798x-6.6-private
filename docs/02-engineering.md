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

周期：在当前 `tmp/v9.x-work` 工作，然后清理，归档到 `archive/v9.x-work`，开始下一阶段。本地改动不计划合入 `main`（单人仓库、单设备适配，无合入管理需要）；`main` 只接收上游变更同步（见 docs/01-rules.md 第 5.2 节）。

### 1.2 提交规范

**前缀**：类型前缀清单、标题与摘要分离规则、scope 用法见 docs/01-rules.md 第 5.1 节（单一事实源在 01，本节不复制清单）。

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

执行以下操作前，必须成功执行 `bash backup-repo.sh`（脚本位于仓库根目录，备份到外置硬盘；备份目标路径以脚本内 `BACKUP_ROOT` 为准——当前为 `/media/rz/284A-3698/repo-backups-0802`，勿按本文档历史路径 `repo-backups/` 判断）：

- `git reset --hard`
- `git rebase`
- `git branch -D`
- `git push --force`
- `rm -rf` 仓库内目录
- 修改 `.dts` / `.dtsi` / `.config` / Kconfig
- 删除或重命名 5 个以上源码文件

外部备份设备未挂载或备份失败时，拒绝执行以上操作；此拒绝为必须级别，不区分指令来源（含用户直接命令）。本仓库不使用 git tag 作为破坏性操作的保护手段（历史教训：tag 指向的对象可能不可达，且发生过删错 tag 的事故）。

---

## 2. AI 工作区与写入权限

### 2.1 可写区域

AI 可以写入：

- `tmp/ai-sessions/` — 会话上下文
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

这些目录在 `tmp/vX.Y-work` 跟踪。当前阶段工作区为 `tmp/v9.x-work`。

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
- 命名：`CONTEXT-YYYYMMDD-NN.md`——NN 为当日序号，两位十进制数字，01 起编，不足两位前导零占位（文件名字典序与时间序一致）
- 会话结束（session-end）备份：`CONTEXT-YYYYMMDD-N-session-end.md`

### 3.3 写什么

固定 6 节骨架（各节详细写法要求见 02-context-archive skill）：

- 核心目标：当前请求是什么、用户在要什么、哪些规则正在生效（含来源与原因）
- 工作状态：分支、HEAD、工作区状态、当前时间（date 实测）、关键文件与目录的完整路径
- 已做工作：按时间序写"动作+依据"（做了什么验证、拿到什么输出、因此判断什么）；推理链并入本节；达不到确定程度的标"待验证"
- 未决问题：逐条列出，每条含建议与判断依据；不确定点全量列出，不预设重要性筛选
- 生效约束：用户指令（口语化表述转专业表述）、系统约束、决策来源和依据
- 下一步计划：数条可下次执行的具体计划（第一步做什么、依据是什么）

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

当前适用范围：`main` 只接收上游变更同步，本节流程用于上游同步后的提交整理。本地改动不计划合入 `main`（见 docs/01-rules.md 第 5.2 节）。

1. 在 `tmp/ai-sessions/` 或当前 `tmp/vX.Y-work` 完成整理。
2. 用户确认后，把干净改动拆分为独立提交。
3. 每个提交必须有明确目的和正确前缀。
4. 提交前调用 `Skill(skill="01-commit-message")` 核对 message。

---

## 5. 上游更新流程

1. 调用 `Skill(skill="08-upstream-pull-only")`。
2. 执行备份：`bash backup-repo.sh`，确认外置硬盘生成新备份 tar 后再继续。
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
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`
- `package/base-files/files/etc/shadow`
- `include/version.mk`
- `.config`
- `configs/tl-7dr7230-v2.config`

---

## 7. 待修正登记（2026-08-15 追加，不直接修改正文）

> 第 1.4 节破坏性操作清单与 hook 实际行为的差异（hook 变更历史见 `tmp/ai-sessions/20260814-hook工具与变更历史.md`，正式同步本文档需用户确认后执行）：

1. **第 1.4 节写"rm -rf 仓库内目录"需备份后执行**——hook 现状（2026-08-15）已升级为 rm 全形态拦死（第二层，含单文件 rm、xargs rm、find -exec rm），比本文档更严；本文档清单未更新。
2. **第 1.4 节清单未覆盖**：git clean（拦死）、mv -f/--force（拦死）、crontab -r（拦死）、git worktree remove（备份后放行）——hook 已生效，本文档无对应条目。
3. 第 1.4 节的备份路径说明（repo-backups-0802 以 BACKUP_ROOT 为准）已同步，无需改。
