# AI 工作规则

> 本文件是 `0621V2` 仓库的 AI 工作总规则。
> `AGENTS.md` 只列常见易违反的强制规则，详细规则在本文件。

---

## 1. 技能（skill）调用强制规则

以下情况出现时，**必须调用 `Skill()` 工具**，由运行时注入技能（skill）内容执行：

| 场景 | 技能（skill） |
|---|---|
| 备份上下文 / 存档 / 上下文压缩 | `02-context-archive` |
| 即将 git commit | `01-commit-message` |
| 即将 reset --hard / rm -rf / push --force / branch -D / rebase | `06-pre-destructive-snapshot` |
| 用户说"拉上游" / "同步 origin" / git fetch origin | `08-upstream-pull-only` |
| 改 SKILL.md 前言区（frontmatter）/ docs/01-rules.md 的节编号 | `03-cross-ref-sync` |
| 写 commit message / docs / SKILL.md / hook stderr | `05-naming-discipline` |
| 新 session 启动后用户首句是任务指令 | `07-session-resume` |
| 单次 Edit/Write >30 行 / 读 ≥3 文件 / 跨 ≥2 文件写 | `04-delegate-to-agent` |

## 2. 分支模型

| 分支 | 用途 | 规则 |
|---|---|---|
| `main` | 主分支 | 严格线性，只放干净、经用户确认的提交 |
| `archive/vX.Y-work` | 历史档案 | 只读，保留旧阶段完整历史 |
| `tmp/vX.Y-work` | AI 工作区 | 存放过程记录、上下文和实验内容 |

## 3. AI 写入权限

- AI 可以写入 `tmp/ai-sessions/` 和当前存在的 `tmp/vX.Y-work`。
- AI 写入 `main` 或 `archive/*` 必须得到用户**明确授权**。
- 过程记录、CONTEXT、日记类内容只写入 `tmp/ai-sessions/` 或 `tmp/vX.Y-work`，`main` 只接收代码、配置和用户确认的文档改动。

## 4. 工作目标

`0621V2` 的目标是保持为干净、可维护、可回溯的固件仓库：
- 每个提交单一目的
- 历史档案完整保留
- AI 工作区与主分支严格隔离

本仓库基于 `0613-snapshots` 重建；`tmp/vX.Y-work` 用于存放 AI 临时过程和实验内容，阶段结束后需要清理。

## 5. 提交规范

### 5.1 main 提交格式

- `v8.1: <description>` — 设备适配、target（目标平台）配置、文档整理等阶段性内容
- `fix: <description>` — 代码修复
- `docs: <description>` — 文档改动
- `tmp: <description>` — 工作区临时记录（只在 `tmp/vX.Y-work` 或 `tmp/ai-sessions/` 使用，不进 `main`）

### 5.2 main 只接受这些提交

- 每个提交只包含一个明确目的
- 使用线性历史（rebase / cherry-pick，不用 merge commit）
- 提交内容是代码、配置或用户确认的文档改动
- 不写 AI 过程记录、CONTEXT、日记类内容进 `main`

## 6. 技能（skill）与钩子（hook）

- `.kimi-code/skills/` 和 `.kimi-code/hooks/` 由用户维护；AI 只使用和维护现有文件。
- 新增技能（skill）或钩子（hook）需用户明确授权。
- 改 SKILL.md 前需调用 `Skill(skill="03-cross-ref-sync")` 检查跨文档引用。
- 改 `AGENTS.md` 或 `.kimi-code/hooks/*.sh` 后，需同步 `/home/rz/.kimi-code/config.toml` 中的 `[[hooks]]` 路径，确保钩子（hook）指向当前仓库。

## 7. 沟通与命名规范

### 7.1 用中文完整解释

每个操作、每个方案、每个决策，都要用**完整的中文句子**解释清楚：

- **做什么**：具体命令或动作
- **为什么**：原因和预期效果
- **影响范围**：会改哪些文件、哪些分支、哪些功能
- **回退方式**：如果出错怎么恢复

用完整的中文句子说明操作、原因、影响范围和回退方式。

### 7.2 命名用字面（literal）动作或直接描述

给事物命名时，优先使用：

- 具体动词 + 具体对象，例如 "TL-7DR7230 LED 配置"
- 直接描述，例如 "上下文压缩前备份"

如果确实需要引入字母序列、数字编号、缩写代号，必须：

1. 先向用户说明用途
2. 用户同意
3. 把定义写进本文档或 `docs/02-engineering.md`
4. 之后才能使用

当前已登记的合法代号只有：

| 代号 | 定义位置 | 用途 |
|---|---|---|
| `wip/pre-*` git tag | 本文档第 7.2 节 | 破坏性操作前快照 |
| `local/v*` git tag | 用户约定 | 本地版本里程碑 |
| `mt798x-mt799x-6.6-mtwifi` | 上游仓库 | 上游分支名 |
| `ECR-版本-序号` 编号 | 本文档第 7.2 节；记录于 `docs/06-device/` | 设备适配变更记录编号（历史 `ECR-7.4-001`、`ECR-v5.0-002`；新阶段 `ECR-v8.1-004`、`ECR-v9.0-001`、`ECR-v9.1-debug-001` 到 `ECR-v9.1-debug-014`）。每条对应一次设备侧变更，含主题、提交、状态。 |

### 7.3 主动约束

- 只执行用户明确授权的操作
- 不确定时先向用户确认，再执行
- 在回复中用中文完整解释，不用仪式型（formulaic）表达

## 8. 文档目录

| 编号范围 | 目录 | 用途 |
|----------|------|------|
| 01-02 | `docs/01-rules.md` `docs/02-engineering.md` | AI 工作规则与工程工作流 |
| 03-04 | `docs/05-research/` | 硬件平台（DTS设备树 / 内核以太网与交换驱动） |
| 05-06 | `docs/05-research/` | 内核加速驱动（HNAT与PPE / WARP-WED卸载引擎） |
| 07-09 | `docs/05-research/` | WiFi驱动（mt_wifi7驱动架构 / 固件与e2p / 高级特性） |
| 10-11 | `docs/05-research/` | WiFi控制面与界面（mtwifi-cfg / luci-app-mtwifi-cfg） |
| 12 | `docs/05-research/` | 网络加速（fullcone NAT与turboacc） |
| 13-14 | `docs/05-research/` | 编译参考（编译宏完整参考 / 编译参数影响分析） |
| 15-17 | `docs/06-device/` | 设备适配（ECR权威/ECR历史/已知问题与决策） |
| 18-19 | `docs/` | 全系统研究总览 / 命令行排障手册 |
| — | `docs/archive/research-v8.1/` | 已归档的 v8.1 阶段研究文档 |
| — | `tmp/ai-sessions/` | AI 会话上下文（保留在工作区） |


