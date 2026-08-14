# AGENTS.md

> 本文件在每次 session 启动时注入 system prompt（32 KB 预算，leaf-first）。
> 目标：把 AI 最容易忽略的强制规则放在最显眼的位置。

---

## 1. Skill 调用强制规则（最高优先级）

以下场景命中时，**必须调用 `Skill()` 工具**，由运行时注入 skill 内容执行：

| 场景关键词 | 必须调用的 skill |
|---|---|
| "备份上下文" / "存档" / 上下文压缩 / 02-context-archive 的 whenToUse 命中 | `Skill(skill="02-context-archive")` |
| 即将 git commit（任何 message） | `Skill(skill="01-commit-message")` |
| 即将 reset --hard / rm -rf 仓库内 / push --force / branch -D / rebase / filter-branch | `Skill(skill="06-pre-destructive-snapshot")` |
| 用户说"拉上游" / "同步 origin" / 即将 git fetch origin | `Skill(skill="08-upstream-pull-only")` |
| 即将改 SKILL.md 的 frontmatter / docs/01-rules.md 的节编号 | `Skill(skill="03-cross-ref-sync")` |
| 即将写 commit message / docs / SKILL.md / hook stderr | `Skill(skill="05-naming-discipline")` |
| 新 session 启动后用户首句是任务指令 | `Skill(skill="07-session-resume")` |
| 用户指令派子代理 / 用户授权范围内自主派发子代理 | `Skill(skill="04-delegate-to-agent")` |


**为什么这一条最重要**：skill 调用率低 是本仓反复出现的问题。skill 内容是对的，whenToUse 是精准的，但模型看到匹配场景后不调 `Skill()` 工具，而是手动读 SKILL.md 执行——这等于跳过了 skill 注册系统。调用 `Skill()` 会让运行时把 skill 内容注入为 user message，比模型自己"记得"更可靠。

---

## 2. 分支模型

- **`main`**：规范主干，严格线性，只放经过用户确认的干净提交、代码改动和文档改动。
- **`archive/vX.Y-work`**：只读历史档案，保留旧阶段完整记录。只在用户授权时参考或提取内容，不参与 `main` 的合并。
- **`tmp/vX.Y-work`**：AI 工作区，放过程记录、上下文、实验性改动。当前阶段工作区可直接在 `tmp/ai-sessions/` 保留未提交文件。
- **上游 remote**：`origin = https://github.com/padavanonly/immortalwrt-mt798x-6.6.git`，单向 pull-only，只从上游拉取。

详细工作流见 `docs/02-engineering.md`。

---

## 3. 仓内规则与文档

**规则**：`docs/01-rules.md` 是全部 AI 工作规则。本文件只列最易违反的。

**技术构成**：`docs/03-知识文档使用指南.md` 是仓库工作复核手册——先验证后阅读（第 0 节阅读顺序、第一部分 10 条验证命令、第六部分事实确认表自测、心智建设与验证方法论）。任何会话压缩后/初始化时都要**按 03 第 0 节阅读顺序执行**：先按任务类型判定表选档——完整执行档：先跑完第一部分 10 条验证命令，再读完全文（含第六部分事实确认表自测），之后才允许动手；基础知识档：读完指定节与命名纪律后才允许动手（2026-08-14 同步：03 阅读顺序两档化）。

规则要点：

- 每个操作、每个方案都要用完整中文句子解释：做什么、为什么、影响范围、怎么回退
- 字母序列、数字编号、缩写代号先向用户说明用途，用户同意并登记到文档后才能使用
- AI 过程记录、CONTEXT、日记只写入 `tmp/ai-sessions/` 或 `tmp/vX.Y-work`
- `main` 只接受代码、配置和用户确认的文档改动，写入 `main` / `archive/*` 必须得到用户明确授权
- commit message 用类型前缀（`docs:` / `fix:` / `tmp:` / 阶段前缀如 `v9.x:`）
- 改 SKILL.md 前调用 `Skill(skill="03-cross-ref-sync")` 检查跨文档引用

---

## 4. 项目概述

- **内容**：immortalwrt MT798x OpenWrt 固件，TL-7DR7230 v2 设备适配
- **上游**：`https://github.com/padavanonly/immortalwrt-mt798x-6.6.git`
- **构建**：OpenWrt buildroot（`make menuconfig` → `make -j$(nproc)`）
- **设备 DTS**：`target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts`
- **当前阶段**：v9.x，设备适配基线完成

---

## 5. Session 启动清单

新 session 启动后（用户首句是任务指令时）：

1. 记录当前分支和 HEAD，不自动切分支
2. 调用 `Skill(skill="07-session-resume")` 执行恢复流程
3. 恢复流程会读 `docs/01-rules.md`（含第 0 节仓库性质指向 `docs/03-知识文档使用指南.md`）+ git status + `tmp/ai-sessions/` 最新 CONTEXT
4. 恢复完成后按 03 第 0 节第 9 步写下开工前行为契约（7 条，写不出等于没读完 03）

---

## 6. 操作边界

- 操作以用户授权为边界
- 有疑问先确认再执行
- 与上游保持 pull-only 关系，push 由用户决定
- `docs/01-rules.md` 的修改经用户确认后执行
- AGENTS.md 的修订经用户确认后执行。若发现 AGENTS.md 内容与当前仓库基线不一致，先提醒用户注意，经用户二次文字确认后方可修订
- 新 skill / hook / 编号体系由用户发起，AI 不主动建议创建
- 仓内文档只放与仓库直接相关的内容

---

## 7. Hook 配置

本仓库使用 kimi-code PreToolUse hook，**单一脚本管三类工具**（2026-08-15 hooks 合并后现状）：

`destructive-bash-guard.sh`（`.kimi-code/hooks/` 下），config.toml 的 `[[hooks]]` matcher 为 `^(Bash|Edit|Write)$`：

1. **Bash 命令守卫（五层）**：第一层超出授权交还用户（提权/push/外发）→ 第二层彻底不可逆拦死（重启关机/格式化/强杀/管道执行/rm 全形态/mv -f/crontab -r/git clean）→ 第三层可逆破坏备份后放行（git 破坏性清单/worktree remove/裸重定向清空，外部备份设备挂载校验+5 分钟备份窗口，不满足则拒绝执行——必须级别，不区分指令来源）→ 第四层写入强制 Edit/Write → 第五层截断强制全量。另配 `[permission]` deny 规则做静态形态兜底（双层防线）。
2. **Edit/Write 守卫**：命中 `.kimi-code/skills/` 的 skill 文件时校验 frontmatter 完整性、字母代号登记、仪式词禁用（原 skill-edit-guard.sh 逻辑已并入，旧文件为空壳待删）。
3. **规则细节与变更历史**：`tmp/ai-sessions/20260814-hook工具与变更历史.md`（唯一权威记录，二十六节）。

Hook 脚本在本仓 `.kimi-code/hooks/` 下。配置路径需指向当前仓库的实际路径，修改 `config.toml` 后重启 kimi-code CLI 生效。
