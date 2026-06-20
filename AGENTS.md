# AGENTS.md

> 本文件在每次 session 启动时注入 system prompt（32 KB 预算，leaf-first）。
> 目标：把 AI 最容易忽略的强制规则放在最显眼的位置。

---

## 1. Skill 调用强制规则（最高优先级）

以下场景命中时，**必须调用 `Skill()` 工具**，不要手动执行：

| 场景关键词 | 必须调用的 skill |
|---|---|
| "备份上下文" / "存档" / 上下文压缩 / context-archive 的 whenToUse 命中 | `Skill(skill="context-archive")` |
| 即将 git commit（任何 message） | `Skill(skill="commit-message")` |
| 即将 reset --hard / rm -rf 仓库内 / push --force / branch -D / rebase / filter-branch | `Skill(skill="pre-destructive-snapshot")` |
| 用户说"拉上游" / "同步 origin" / 即将 git fetch origin | `Skill(skill="upstream-pull-only")` |
| 即将改 SKILL.md 的 frontmatter / docs/01-rules.md 的 § 编号 | `Skill(skill="cross-ref-sync")` |
| 即将写 commit message / docs / SKILL.md / hook stderr | `Skill(skill="naming-discipline")` |
| 新 session 启动后用户首句不是问候 | `Skill(skill="session-resume")` |
| 单次 Edit/Write >30 行 / 读 ≥3 个文件 / 跨 ≥2 文件写 / 全链路任务 | `Skill(skill="delegate-to-agent")` |

**为什么这一条最重要**：skill 调用率 0 是本仓反复出现的问题。skill 内容是对的，whenToUse 是精准的，但模型看到匹配场景后不调 `Skill()` 工具，而是手动读 SKILL.md 执行——这等于跳过了 skill 注册系统。调用 `Skill()` 会让运行时把 skill 内容注入为 user message，比模型自己"记得"更可靠。

---

## 2. 分支模型

- **`main`**：规范主干，严格线性，只放经过用户确认的干净提交。无 AI 过程记录、无 merge commit。
- **`archive/vX.Y-work`**：只读历史档案，保留旧阶段完整记录。不直接修改，不和 `main` 合并。
- **`tmp/vX.Y-work`**：AI 工作区，放过程记录、上下文、实验性改动。当前是 `tmp/v8.1-work`。
- **上游 remote**：`origin` 指向本地 `mt798x-6.6-mtwifi-new`，单向 pull-only，永不 push。

详细工作流见 `docs/02-engineering.md`。

---

## 3. 仓内规则总章

`docs/01-rules.md` 是全部 AI 工作规则（§1-§9，115 行）。本文件不重复其内容，只列最易违反的：

- 不写字母代号（Turn99 / agent-7 / U10 / R6 等），不写仪式词（铁律 / 黄金法则 / 封盘 / 决策点）
- 不直接在 `main` commit（AI 过程记录进入 `tmp/v8.1-work`）
- 写入 `main` / `archive/*` 前必须得到用户明确授权
- commit message 用类型前缀（`v8.1:` / `fix:` / `docs:` / `tmp:`）
- 改 SKILL.md 前看 `docs/01-rules.md` §6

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

新 session 启动后（用户首句不是问候时）：

1. `git checkout tmp/v8.1-work`（`main` 无 AI 过程文档，需先切到 AI 工作区）
2. 调用 `Skill(skill="session-resume")` 执行恢复流程
3. 恢复流程会读 `docs/01-rules.md` + git status + 最新 CONTEXT

---

## 6. 禁止事项

- 不主动改 `docs/01-rules.md`（除非用户明确要求）
- 不主动写 CONTEXT（除非 context-archive skill 触发或用户要求）
- 不主动 push origin（永不）
- 不主动启动 AGENTS.md 修订流程（本文件仅用户授权后改）
- 不在仓内复制桌面工作流文档
- 不创造新口令 / 新编号体系 / 新 skill / 新 hook（除非用户要求）
