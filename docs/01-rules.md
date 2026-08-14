# AI 工作规则

> 本文件是 `0621V2` 仓库的 AI 工作总规则。
> `AGENTS.md` 只列常见易违反的强制规则，详细规则在本文件。

---

## 0. 仓库性质

本仓库是 MT7988D + MT7992 的 ImmortalWrt 固件，本质上是一个 MTK SDK 构建产物。Wi-Fi 驱动栈、硬件加速引擎、和配置体系来自 MTK 专有方案，使用自有 OS 抽象层和私有接口。

新会话启动后，在分析或修改任何行为之前，必须先按 `docs/03-知识文档使用指南.md` 第 0 节的阅读顺序执行：按任务类型判定表选档——完整执行档：先跑完第一部分 10 条验证命令，再读完全文（含第六部分事实确认表自测），之后才允许动手；基础知识档：读完指定节与命名纪律后才允许动手。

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
| 用户指令派子代理 / 用户授权范围内自主派发子代理 | `04-delegate-to-agent` |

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

本仓库基于 `0613-snapshots` 重建；`tmp/vX.Y-work` 用于存放 AI 临时过程和实验内容，阶段结束后由 AI 提示用户清理（删除 `tmp/` 下不再需要的临时文件和 CONTEXT），经用户明确授权后执行删除。

## 5. 提交规范

### 5.1 main 提交格式

- `v9.x: <description>` — 设备适配、target（目标平台）配置、文档整理等阶段性内容
- `fix: <description>` — 代码修复
- `docs: <description>` — 文档改动
- `tmp: <description>` — 工作区临时记录（只在 `tmp/vX.Y-work` 或 `tmp/ai-sessions/` 使用，不进 `main`）

### 5.2 main 只接受这些提交

- 每个提交只包含一个明确目的
- 使用线性历史（rebase / cherry-pick，不用 merge commit）
- 提交内容是代码、配置或用户确认的文档改动
- 不写 AI 过程记录、CONTEXT、日记类内容进 `main`

> `main` 的定位是只接收上游变更同步。本地改动不计划合入：本仓库为单人仓库、单设备适配，没有合入 `main` 的管理需要。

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
| `local/v*` git tag | 用户约定 | 本地版本里程碑 |
| `mt798x-mt799x-6.6-mtwifi` | 上游仓库 | 上游分支名 |
| `ECR-vx.x-xxx` 编号（例如 `ECR-v9.1-001`）| 本文档第 7.2 节；记录于 `docs/06-device/0601-设备-ECR权威清单.md` | 设备适配变更记录编号，随版本自动迭代。全部历史编号（V4 至当前版本）在 0601 中持续维护，每条对应一次设备侧变更，含主题、提交、状态（已处理/保留/订正/作废/判断项） |
| hook 范围编号 1-7 | 本文档第 7.2 节（2026-08-15 登记）；详细规则清单在 `destructive-bash-guard.sh` 各范围前置说明与 `tmp/ai-sessions/20260814-hook工具与变更历史.md` 第三十一节 | hook 规则按范围编号：1=Edit/Write 守卫、2=门控预处理例外、3=超出授权（原第一层）、4=彻底不可逆（原第二层）、5=可逆备份（原第三层）、6=写入强制工具（原第四层）、7=证据截断筛选（原第五层）。编号落在定稿层（稳定骨架），层内规则以区域前置说明描述，新增规则追加不后插 |

### 7.3 操作与沟通约束

- 全程使用中文思考（reasoning/thinking 语言为中文），确保用户可审查推理过程
- 只执行用户明确授权的操作
- 不确定时先向用户完整解释不确认之处（尤其是 git 仓库操作时，用中文解释将要执行的具体步骤和影响），经用户确认后再执行
- 在回复中用中文完整解释，不用仪式型（formulaic）表达
- 破坏性操作前必须成功执行 `bash backup-repo.sh`（脚本位于仓库根目录，备份到外置硬盘）；备份失败或外部备份设备未挂载时拒绝执行 destructive 操作，此拒绝为必须级别，不区分指令来源（含用户直接命令）
- 写文件只用 Edit/Write 工具（2026-08-14 登记）：shell 重定向写入（cat/echo/printf/heredoc、sed -i、tee、dd of= 等）无前后缀验证，写错位置或失败会静默且不可验证；工具写入有 old/new 前后缀匹配与返回结果，可验证。此条由 hook 第四层强制

## 8. 文档目录

| 编号 | 文件 | 用途 |
|------|------|------|
| 01 | `docs/01-rules.md` | AI 工作规则 |
| 02 | `docs/02-engineering.md` | 工程工作流 |
| 03 | `docs/03-知识文档使用指南.md` | 仓库工作复核手册（先验证后阅读：阅读顺序/验证命令/方法论/产出标准） |
| 04 | `docs/04-命令行排障手册.md` | 命令行排障手册 |
| 0501-0530 | `docs/05-research/` | 深度知识文档 30 篇（MT7992 芯片/寄存器/交换/有线侧 HNAT/无线侧 WHNAT/内核补丁/wlan-hwifi/HwCtrl/Common/安全/AP/STA/Feature/OS 集成/卸载架构/WED/WOCPU/MCU/以太网/配置面/DTS/故障传播链/sr_cmd 空间复用/归档审计/iwpriv 手册/MCU 科普/编译宏参考/故障恢复路径/Ralink 根基与 MTK 演进/WEXT 内核 API 与 ioctl 路径） |
| 0601-0699 | `docs/06-device/` | 设备适配（ECR 权威清单/已知问题与决策/变更日志与历史归档【已废弃】） |
| — | `docs/archive/research-v8.1/` | 已归档的 v8.1 阶段研究文档 |
| — | `docs/archive/research-v9.2/` | 已归档的 v9.2 旧工程层文档与 tmp 研究文档 |
| — | `tmp/ai-sessions/` | AI 会话上下文（保留在工作区） |

---

## 9. 待修正登记（2026-08-15 追加，不直接修改正文）

> hook 行为与本文档条款的同步状态（hook 变更历史见 `tmp/ai-sessions/20260814-hook工具与变更历史.md`，正式同步本文档需用户确认后执行）：

1. **第 7.3 节只登记了"写入只用 Edit/Write"（2026-08-14）**——2026-08-15 起 hook 行为新增：rm 全形态拦死（直接删除不可逆不区分位置）、git clean 拦死、mv -f/--force 拦死、crontab -r 拦死、git worktree remove 备份后放行、git log 自带条数 N≤50 拦。这些规则在本文档尚无对应条款，hook 的"依据"目前直接引用 hook 文档本身。
2. **第 7.2 节合法代号表**——Turn[N]/agent-[N] 等违规形态的示例（05-naming-discipline 引用处）与 hook Edit/Write 守卫的校验正则（方括号+纯数字双形态）已对齐，本文档无需改。


