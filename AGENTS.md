# AGENTS.md

> 本文件在每次 session 启动时注入 system prompt（32 KB 预算，leaf-first）。
> 目标：把 AI 最容易忽略的强制规则放在最显眼的位置。

---

## 1. Skill 调用强制规则（最高优先级）

以下场景命中时，**必须调用 `Skill()` 工具**，由运行时注入 skill 内容执行：

| 场景关键词 | 必须调用的 skill |
|---|---|
| "备份上下文" / "存档" / 上下文压缩 / context-archive 的 whenToUse 命中 | `Skill(skill="context-archive")` |
| 即将 git commit（任何 message） | `Skill(skill="commit-message")` |
| 即将 reset --hard / rm -rf 仓库内 / push --force / branch -D / rebase / filter-branch | `Skill(skill="pre-destructive-snapshot")` |
| 用户说"拉上游" / "同步 origin" / 即将 git fetch origin | `Skill(skill="upstream-pull-only")` |
| 即将改 SKILL.md 的 frontmatter / docs/01-rules.md 的节编号 | `Skill(skill="cross-ref-sync")` |
| 即将写 commit message / docs / SKILL.md / hook stderr | `Skill(skill="naming-discipline")` |
| 新 session 启动后用户首句是任务指令 | `Skill(skill="session-resume")` |
| 单次 Edit/Write >30 行 / 读 ≥3 个文件 / 跨 ≥2 文件写 / 全链路任务 | `Skill(skill="delegate-to-agent")` |

**为什么这一条最重要**：skill 调用率 0 是本仓反复出现的问题。skill 内容是对的，whenToUse 是精准的，但模型看到匹配场景后不调 `Skill()` 工具，而是手动读 SKILL.md 执行——这等于跳过了 skill 注册系统。调用 `Skill()` 会让运行时把 skill 内容注入为 user message，比模型自己"记得"更可靠。

---

## 2. 分支模型

- **`main`**：规范主干，严格线性，只放经过用户确认的干净提交。无 AI 过程记录、无 merge commit。
- **`archive/vX.Y-work`**：只读历史档案，保留旧阶段完整记录。只在用户授权时参考或提取内容，不参与 `main` 的合并。
- **`tmp/vX.Y-work`**：AI 工作区，放过程记录、上下文、实验性改动。当前阶段工作区可直接在 `tmp/ai-sessions/` 保留未提交文件。
- **上游 remote**：`origin = https://github.com/padavanonly/immortalwrt-mt798x-6.6.git`，单向 pull-only，只从上游拉取。

详细工作流见 `docs/02-engineering.md`。

---

## 3. 仓内规则总章

`docs/01-rules.md` 是全部 AI 工作规则。本文件不重复其内容，只列最易违反的：

- 每个操作、每个方案都要用**完整的中文句子**解释清楚：做什么、为什么、影响范围、怎么回退
- 需要字母序列、数字编号、缩写代号时，先向用户说明用途，用户同意并写入文档后才能使用
- AI 过程记录、CONTEXT、日记类内容只写入 `tmp/ai-sessions/` 或 `tmp/vX.Y-work`，`main` 只接收代码、配置和用户确认的文档改动
- 写入 `main` / `archive/*` 前必须得到用户明确授权
- commit message 用类型前缀（`v8.1:` / `fix:` / `docs:` / `tmp:`）
- 改 SKILL.md 前看 `docs/01-rules.md` 第 6 节

---

## 4. 项目概述

- **仓库**：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`
- **内容**：immortalwrt MT798x OpenWrt 固件，TL-7DR7230 v2 设备适配
- **上游**：`https://github.com/padavanonly/immortalwrt-mt798x-6.6.git`
- **构建**：标准 OpenWrt buildroot（`make menuconfig` → `make -j$(nproc)`）
- **设备 DTS**：`target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts`
- **当前阶段**：v8.1，device 适配 baseline 已完成，待编译验证

---

## 5. Session 启动清单

新 session 启动后（用户首句是任务指令时）：

1. 切到 `main` 分支
2. 调用 `Skill(skill="session-resume")` 执行恢复流程
3. 恢复流程会读 `docs/01-rules.md` + git status + `tmp/ai-sessions/` 最新 CONTEXT

---

## 6. 主动约束

- 只执行用户明确授权的操作
- 不确定时先向用户确认，再执行
- push origin 只在用户明确要求时讨论，默认只从上游拉取
- 改 `docs/01-rules.md` 需用户明确授权
- 启动 AGENTS.md 修订流程需用户明确授权
- 改 `AGENTS.md` 或 `.kimi-code/hooks/*.sh` 后，提醒用户同步 `/home/rz/.kimi-code/config.toml` 的 `[[hooks]]` 路径
- 仓内文档只放与仓库直接相关的内容
- 新口令 / 新编号体系 / 新 skill / 新 hook 需用户明确要求后再创建

---

## 7. Hook 配置

本仓库使用 kimi-code PreToolUse hook 做两件事：

1. **Edit/Write `.kimi-code/skills/**/SKILL.md` 时**：校验 frontmatter 是否完整，内容是否含未登记字母代号或仪式型词。
2. **Bash 执行 destructive 命令时**：检查是否已打 `wip/pre-*` 快照 tag。

把下面整块内容复制到 `.kimi-code/config.toml`。**注意路径必须是 `0621V2`，不要复制成 `0620`**：

```toml
[[hooks]]
event = "PreToolUse"
matcher = "^(Edit|Write)$"
command = "/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/hooks/skill-edit-guard.sh"
timeout = 5

[[hooks]]
event = "PreToolUse"
matcher = "^Bash$"
command = "/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2/.kimi-code/hooks/destructive-bash-guard.sh"
timeout = 5
```

修改 `config.toml` 后需**重启 kimi-code CLI** 才会生效。验证命令：

```bash
bash .kimi-code/hooks/test-hooks.sh
```
