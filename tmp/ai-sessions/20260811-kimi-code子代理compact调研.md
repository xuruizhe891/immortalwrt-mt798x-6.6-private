# 2026-08-11 kimi-code CLI 子代理上下文压缩（compact/compaction）调研

调研对象：`/home/rz/Openwrt Developer/kimi-code`（kimi-code CLI 官方仓库，当前内容快照）。
辅助材料：本仓库 `tmp/ai-sessions/20260810-wire格式全类型清单.md`（wire.jsonl 实测清单）。
结论以官方仓库当前内容为准；文档与源码矛盾处两个都列并标注。

---

## 问题 1：kimi-code CLI 的子代理上下文是否支持压缩/compact/compaction？

**结论**：支持——压缩机制（full compaction）是 **Agent 作用域级服务**，子代理与主会话跑同一套 loop 机制，每个子代理在创建时就装配了完整的自动压缩能力（阈值触发、溢出恢复、压缩落盘）；子代理不存在"上下文满了只能终止"的限制。但本仓库实测的子代理 wire 记录中**从未出现任何压缩记录**，说明在实测负载下子代理从未到达自动触发阈值。

**证据（源码实证 + 实测）**：

1. 压缩服务注册在 `LifecycleScope.Agent`，`ScopeActivation.OnScopeCreated`（作用域一创建就实例化，主会话与子代理一视同仁）：
   - `packages/agent-core-v2/src/agent/fullCompaction/fullCompactionService.ts:897-903`
     ```
     registerScopedService(
       LifecycleScope.Agent,
       IAgentFullCompactionService,
       AgentFullCompactionService,
       ScopeActivation.OnScopeCreated,
       'fullCompaction',
     );
     ```
   - 文件头注释（同文件 :15-17）："Bound at Agent scope and constructed with the scope so the overflow recovery handler registers before the first turn runs."
   - 作用域层级 `App → Workspace → Session → Agent`（`packages/agent-core-v2/src/app/scopes.ts:19-24`）；子代理是独立的 Agent scope（`packages/agent-core-v2/src/session/agentLifecycle/agentLifecycleService.ts:146-175`，`doCreate` 中 `this.ctx.scope('agents/${agentId}')`）。

2. 子代理的 turn 由目标 agent 自己的 `IAgentPromptService` + `IAgentLoopService` 驱动（与主会话同一套 loop，压缩 hooks 挂在 loop 上）：
   - `packages/agent-core-v2/src/session/subagent/runAgentTurn.ts:45-69`：`const promptService = target.accessor.get(IAgentPromptService); ... await promptService.enqueue(...)`，`awaitRun` 中 `const loop = target.accessor.get(IAgentLoopService)`（:78）。
   - `fullCompactionService.ts:190-201`：压缩检查挂在 `loopService.hooks.onWillBeginStep` / `onDidFinishStep`——每个 agent 的每一步都跑。

3. 实测（wire）：子代理类型集合是主会话的子集，**不含任何压缩类型**：
   - `tmp/ai-sessions/20260810-wire格式全类型清单.md:48-79`：26 种顶层类型中，`full_compaction.begin`（16 条）、`full_compaction.cancel`（1）、`full_compaction.complete`（15）、`context.apply_compaction`（15）**全部仅主会话**；子代理 13 种类型无压缩类。
   - 同文件 :260：`llm.request.kind` 取值 `loop 3417 / compaction 16 / question 2`（主会话），子代理 216 条 `llm.request` 全部是 loop 类型——**子代理从未发起过压缩 LLM 轮次**。

**为什么实测没触发**：自动触发阈值是上下文用量 ≥ 模型窗口 × 85%（见问题 2）。实测子代理（deepseek-v4-flash）在 45–50 万 token 用量时距阈值尚远，所以 wire 无压缩记录。这不代表不支持，只代表没到阈值。子代理 wire 的 `llm.request.maxTokens` 实测为 384000（主会话 1048576），与"1M 窗口"的关系未能从仓库源码确认（见「调研过程」第 5 条）。

**置信度**：机制存在 = 源码实证；子代理从未触发 = 实测（样本：agent-13 等，wire 快照 1744 行，2026-08-10）。

---

## 问题 2：如果支持，触发方式是什么？压缩后保留什么？

**结论**：两种触发——（a）**自动**：loop 每一步前检查，用量 ≥ 模型最大上下文 × `triggerRatio`（默认 0.85）或剩余窗口不足 `reserved_context_size`（默认 5 万 token）时触发，另有过载（API 413 / CONTEXT_OVERFLOW）恢复触发；（b）**手动**：`/compact [<instruction>]` 命令（仅空闲时可发）。压缩后保留 = LLM 写的第一人称交接便条（handoff note）+ 少量真实用户消息（头尾）+ 省略说明；任务指令类消息（含子代理的 system_trigger 任务 prompt）会被丢弃、不保留原文。

**证据**：

1. 自动触发阈值（源码实证）：
   - `packages/agent-core-v2/src/agent/fullCompaction/strategy.ts:18-28`：`DEFAULT_COMPACTION_CONFIG = { triggerRatio: 0.85, blockRatio: 0.85, reservedContextSize: 50_000, maxRecentMessages: 4, ... }`。
   - `strategy.ts:116-135`：`shouldCompact` = `usedSize >= maxSize * triggerRatio` 或剩余窗口不足 reserved 值。
   - 每步检查：`fullCompactionService.ts:472-497`（`beforeStep` → `checkAutoCompaction`；`afterStep` 再查一次）；`beginAutoCompaction` → `begin({ source: 'auto' })`（:499-511）。
   - 溢出恢复：`fullCompactionService.ts:298-311`（`shouldRecoverFromContextOverflow`，`ErrorCodes.CONTEXT_OVERFLOW` / 413）、`:442-451`（`recoverFromContextOverflow` 强制触发压缩并阻塞该步）。
   - 同一轮内可压缩多次，上限 `maxCompactionPerTurn`（默认 Infinity，`strategy.ts:66-68`）。

2. 手动触发（源码 + 文档）：
   - `/compact [<instruction>]` 命令：`docs/en/reference/slash-commands.md:35`（"Compact the current conversation context… an optional custom instruction can hint to the model what to preserve"）；`docs/en/guides/sessions.md:66-78`。
   - 实现链路：`apps/kimi-code/src/tui/commands/config.ts:219-227`（`handleCompactCommand` → `session.compact({instruction})`）→ `packages/node-sdk/src/sdk-rpc-client-v2.ts:1531-1537`（`compact()` → `IAgentFullCompactionService.begin({ source: 'manual', instruction })`）。
   - **手动压缩要求 agent 空闲**：`fullCompactionService.ts:364-369` —— `'Cannot compact while a turn is active. Wait for it to finish, then retry.'`（空历史也拒绝：`ErrorCodes.COMPACTION_UNABLE`，:359-371）。

3. 配置项（可调阈值）：
   - `loop_control.reserved_context_size`（文档记载）：`docs/en/configuration/config-files.md:251` —— "Number of tokens reserved for model output; automatic compaction is triggered when the remaining context window falls below this value"。
   - `loop_control.compactionTriggerRatio`（**源码有、文档未记载**）：`packages/agent-core-v2/src/agent/loop/configSection.ts:41`（`z.number().min(0.5).max(0.99).optional()`），经 `profileService.ts:599-600` 进入 `resolveModelContext()`。grep 全文档无此字段——见「调研过程」第 4 条矛盾记录。

4. 压缩后保留什么（源码实证）：
   - **压缩摘要 = LLM 按模板写的"第一人称交接便条"**：`packages/agent-core-v2/src/agent/fullCompaction/compaction-instruction.md:1-73`。模板明确要求写：最新请求的意图、当前生效的指令与约束（"The instructions and constraints currently in force"）、已完成工作（高保真，含精确命令/路径/结果）、仍不知道的内容、后续计划；"Make the note self-sufficient: the next turn will see only your most recent user messages and this note"。末行 `${custom_instruction_block}` 即 `/compact` 的 instruction 参数。
   - **保留的真实用户消息**：`packages/agent-core-v2/src/agent/contextMemory/compactionHandoff.ts:104-138` —— `selectCompactionUserMessages(..., COMPACT_USER_MESSAGE_MAX_TOKENS=20_000, COMPACT_USER_MESSAGE_HEAD_TOKENS=2_000)`，即最旧一段（≤2 千 token）+ 最新一段（合计 ≤2 万 token），中间省略时插入省略说明（:164-170，`<system-reminder>` 注明被省略的 token 量并指向文末摘要）。
   - **压缩后的上下文形状** = 保留的用户消息 + 省略说明（如有）+ `origin.kind='compaction_summary'` 的摘要消息（:137、:146-153）。
   - **任务指令/注入类消息全部丢弃**：`compactionHandoff.ts:186-212` `compactionUserMessageDisposition`——`origin.kind` 为 `system_trigger / injection / skill_activation(非用户slash) / task / shell_command / retry / cron_job / hook_result` 的一律 `'drop'`；只有 `kind='user'` 保留。**子代理的任务指令 origin 正是 `system_trigger`**（`runAgentTurn.ts:31-34`：`AGENT_RUN_PROMPT_ORIGIN = { kind: 'system_trigger', name: 'subagent' }`）——即子代理压缩时，其任务 prompt 原文会被丢弃，任务内容只靠压缩摘要保留，任务持续性完全依赖摘要质量。
   - 压缩完成后刷新系统提示并重注入上下文条目：`fullCompactionService.ts:553-562`（`profile.refreshSystemPrompt()` + `contextInjector.injectAfterCompaction()`）。
   - 实测样例（主会话）：`context.apply_compaction`，`tokensBefore 477281 → tokensAfter 9644`，`keptUserMessageCount 20`（wire 清单 :242-253）。

**置信度**：源码实证（机制）+ 文档记载（`/compact`、`reserved_context_size`）+ 实测（主会话 apply_compaction 样例）。

---

## 问题 3：官方文档或源码里有没有压缩后行为变化的说明/注意事项？

**结论**：官方文档没有专门针对"压缩后纪律遗忘/任务漂移"的说明（尤其没有任何子代理压缩后的注意事项）；源码层面对压缩后行为有明确设计——交接便条必须自足（替代被清空的历史）、压缩时系统提示刷新 + 上下文注入重放、且被丢弃消息的判定规则中"任务指令类消息（system_trigger）一律丢弃"是子代理特有的风险点。

**证据**：

1. 压缩后上下文将被替换为"交接便条 + 少量保留消息"，模板明确告知模型"下个轮次只能看到最近的用户消息和这张便条"：
   - `packages/agent-core-v2/src/agent/fullCompaction/compaction-instruction.md:14-16`："Make the note self-sufficient: the next turn will see only your most recent user messages and this note — every assistant message, tool call, and tool result above will be gone."
   - 模板还要求诚实标注未验证状态（:61-64："If an earlier step claimed something was done but was never verified … say so plainly and treat it as unverified rather than fact"）——即官方设计上认可压缩存在信息损失风险，用"自足便条"来对冲。

2. 压缩后重新注入：系统提示刷新（`fullCompactionService.ts:556` `profile.refreshSystemPrompt()`）与 `contextInjector.injectAfterCompaction()`（:561，`contextInjectorService.ts:108-111` 置 `isNewTurn=true` 后重跑全部注册注入条目）。当前仓库代码中未检索到任何 `contextInjector.register(...)` 的调用方（grep `packages/agent-core-v2/src`、`apps/kimi-code/src` 均无命中；可能的调用方在其他包或 dist，未追查）——见「调研过程」第 3 条。

3. 与压缩相关的 hooks（文档记载，主/子代理同样生效）：`docs/en/customization/hooks.md:120-121` —— `PreCompact`（参数 `manual`/`auto`，返回值忽略）、`PostCompact`（观察型）。

4. 文档中能找到的与压缩行为相关说明仅此而已：`sessions.md:66-78`（自动+手动压缩、instruction hint）、`slash-commands.md:35`、`config-files.md:251`（reserved_context_size）、`config-files.md:359-363`（注释掉的 `experimental.micro_compaction`：默认 false，开启后自动修剪旧的大 tool result——处于注释块中，当前未生效）。**官方文档没有任何"压缩后纪律遗忘/任务漂移"的注意事项**（搜 `docs/en`、`docs/zh` 全部 compact 命中如上）。

5. 子代理特有风险（源码推导，官方未说明）：子代理的整个任务指令是 `origin.kind='system_trigger'`，按 `compactionHandoff.ts:199` 在压缩时被丢弃；子代理上下文里"真实用户消息"只有这一条（wire 实测子代理 `context.append_message` 全为 injection/system_trigger，无 kind='user'，wire 清单 :202-221）。因此**子代理一旦压缩，其原始任务 prompt 与全部工具记录都会消失，只剩摘要**——官方既无文档提示，也无针对子代理的保留策略。

**置信度**：官方文档无专门说明 = 文档实证（搜遍 en/zh 无命中）；源码行为 = 源码实证；子代理风险点 = 源码 + wire 实测推导，标注为推测成分。

---

## 问题 4：主会话能否主动强制某个正在运行的子代理做 compact？

**结论**：**当前 CLI（agent-core-v2 引擎，默认）没有公开途径**。三个层面：CLI TUI 的 `/compact` 只作用于"当前交互 agent"（默认主会话）；`Agent` 工具的输入 schema 没有 compact 参数（主会话无法通过工具调用让子代理压缩）；v2 的 RPC 面只实现了 `cancelCompaction`，`BeginCompactionPayload` 接口定义了但没有实现引用。唯一理论途径在 SDK 层——`withInteractiveAgent(agentId, ...)` 切换目标 agent 后调用 `compact()` 可对任意 agent（含子代理）发手动压缩，但这是宿主（如自定义 SDK 集成）能力，CLI/VSCode 宿主均未暴露此 UI。且手动压缩要求目标 agent **空闲**（`fullCompactionService.ts:364-369`）——正在运行的子代理无法压缩，只能等它空闲或先打断。

**证据**：

1. `/compact` 作用于 `interactiveAgentId`（默认 `MAIN_AGENT_ID`）：
   - `packages/node-sdk/src/rpc.ts:151-153`：`get interactiveAgentId() { return this.interactiveAgentScope.getStore() ?? MAIN_AGENT_ID; }`；`:155-157` `withInteractiveAgent(agentId, fn)` 可临时切换。
   - `packages/node-sdk/src/sdk-rpc-client-v2.ts:1347-1356`：`agentScope(sessionId)` 用 `this.interactiveAgentId` 取目标 agent；`:1531-1537` `compact()` 走 `agentScope` → `begin({source:'manual'})`。
   - CLI TUI 的 `/compact` 处理（`apps/kimi-code/src/tui/commands/config.ts:219-227`）没有任何 agentId 参数，即固定作用于交互 agent（main）。
   - vscode 宿主的 `compactHostAction`（`apps/vscode/src/runtime/session-runtime.ts:294`）同样是主会话动作，未发现对子代理 compact 的 UI（grep `apps/vscode/src` 无 `withInteractiveAgent` 调用）。

2. `Agent` 工具（主会话派子代理的唯一通道）无 compact 参数：
   - `packages/agent-core-v2/src/agent/tools/agent/agent.ts:37-64`：输入仅 `prompt / description / subagent_type / resume / run_in_background / model`；无 compact/steer 类参数。

3. v2 RPC 面没有 beginCompaction 实现：
   - `packages/agent-core-v2/src/agent/rpc/core-api.ts:303-316`：`AgentAPI` 只有 `cancelCompaction`，无 `beginCompaction`；`:161-163` `BeginCompactionPayload` 接口存在，但全包 grep 仅定义处一处命中——**无任何实现/调用方**（死接口）。

4. 手动压缩的 busy 限制（源码实证）：
   - `fullCompactionService.ts:364-369`：`source === 'manual'` 且 loop 状态非 `idle` 时抛 `COMPACTION_UNABLE`（"Cannot compact while a turn is active"）。
   - 自动压缩则可在 turn 运行中发生（`beforeStep` 检查 + `block` 阻塞当前步等待压缩完成，:472-478、:513-525）——即运行中的子代理**自己**到达阈值时会压缩（`begin({source:'auto'})` 无 idle 限制，:499-511），但主会话无法替它发起。

5. v1（legacy 引擎，非默认）差异：`packages/agent-core/src/session/rpc.ts:196-197` —— `async beginCompaction({ agentId, ...payload }: AgentScopedPayload<BeginCompactionPayload>)`，即 v1 的 RPC 层**带 agentId**，SDK 调用方可指定任意 agent。但 CLI 默认 v2（`apps/kimi-code/src/cli/run-shell.ts:84-86`："agent-core-v2 route is the default (same engine gate as `kimi -p`)"；`cli/v2/*` 均从 `@moonshot-ai/agent-core-v2` 导入），v1 的带 agentId beginCompaction 在当前默认引擎下不可用。

**置信度**：CLI 无公开途径 = 源码实证；SDK `withInteractiveAgent + compact` 理论途径 = 源码实证（但未实测，标注未验证）；v1 差异 = 源码实证。

---

## 调研过程

### 查过的路径（官方仓库）
- `packages/agent-core-v2/src/agent/fullCompaction/`：`fullCompactionService.ts`（全 903 行分段读完）、`strategy.ts`（全 266 行）、`compaction-instruction.md`（全 75 行）、`types.ts`、`compactionOps.ts`（grep）。
- `packages/agent-core-v2/src/agent/contextMemory/`：`compactionHandoff.ts`（1-225 行）、`compaction-summary-prefix.md`、`contextMemoryService.ts`（grep）。
- `packages/agent-core-v2/src/agent/contextInjector/`：`contextInjectorService.ts`（重点 `injectAfterCompaction`）。
- `packages/agent-core-v2/src/session/agentLifecycle/`：`agentLifecycleService.ts`（1-200 行）。
- `packages/agent-core-v2/src/session/subagent/`：`runAgentTurn.ts`（1-120 行）、`configSection.ts`（grep 无 compact 字段）。
- `packages/agent-core-v2/src/agent/tools/agent/`：`agent.ts`（全 97 行）、`agentTool.ts`（1-200 行）、`agent.md`（全 16 行）。
- `packages/agent-core-v2/src/agent/rpc/`：`core-api.ts`（AgentAPI 段）、`rpcService.ts`（cancelCompaction 段）。
- `packages/agent-core-v2/src/agent/loop/configSection.ts`、`src/agent/profile/profileService.ts`（resolveModelContext 段）、`src/app/scopes.ts`（全 26 行）。
- `packages/node-sdk/src/`：`sdk-rpc-client-v2.ts`（agentScope/compact 段）、`rpc.ts`（interactiveAgentId 段）、`session.ts`（compact 段）、`kimi-harness.ts`（grep）。
- `apps/kimi-code/src/tui/commands/`：`config.ts`（handleCompactCommand）、`dispatch.ts`、`registry.ts`、`cache-hint-controller.ts`（compact 段）。
- `apps/vscode/src/`：`runtime/session-runtime.ts`（compactHostAction）、`handlers/slash-command.ts`（grep，无子代理 compact UI）。
- `packages/agent-core/`（v1）：`src/session/rpc.ts`（beginCompaction 带 agentId）、`src/rpc/core-api.ts`（BeginCompactionPayload）。
- 文档：`docs/en/{reference/slash-commands.md, guides/sessions.md, guides/interaction.md, configuration/config-files.md, customization/hooks.md, customization/agents.md}`；`docs/zh` 对应文件（grep compact 命中同 en）。
- 本仓库：`tmp/ai-sessions/20260810-wire格式全类型清单.md`（前 300 行 + 关键段）。

### 没找到的
- 任何"子代理压缩/子代理上下文管理"的专门文档或代码路径——官方将子代理视为普通 Agent 作用域，压缩机制完全共用，无特判。
- `contextInjector.register(...)` 的调用方：grep `packages/agent-core-v2/src` 与 `apps/kimi-code/src` 均无命中；`apps/vis`、`packages/klient` 未逐包排查（不影响结论）。
- `loop_control.compactionTriggerRatio` 在官方文档中的记载（源码有 schema，文档无）。

### 异常、报错、与预期不符的情况（原样记录）
1. **hook 拒绝**：Bash 命令 `grep ... | head -20` 被仓库 PreToolUse hook 拒绝（"head 无参数截断"），改为不带 head 的全量 grep 后通过。共 2 次（`src/agent` 目录列举、`packages/klient/src` 搜索）。
2. **文档与源码矛盾**：`loop_control.compactionTriggerRatio`（0.5–0.99）在源码 `configSection.ts:41` 存在且被 `profileService.ts:600` 消费，但 `docs/en/configuration/config-files.md` 的 `loop_control` 表格（:247-251）只列了 `max_steps_per_turn` / `max_attempts_per_step` / `reserved_context_size` 三个字段——文档缺失该配置项（源码为实、文档未记载）。
3. **死接口**：v2 `core-api.ts:161-163` 的 `BeginCompactionPayload` 定义了但全包无任何使用处（grep 仅定义处 1 命中）；`AgentAPI` 只有 `cancelCompaction` 没有 `beginCompaction`。与 v1（`agent-core/src/session/rpc.ts:196`，带 agentId 的 `beginCompaction`）不一致——v1 有完整实现、v2 未实现。
4. **`experimental.micro_compaction` 处于注释块**：`config-files.md:356-364` 整个 `experimental` 小节被 `<!-- -->` 注释掉，当前文档不生效（源码中是否仍有 micro_compaction 未追查）。
5. **maxTokens 数值疑点**：wire 实测 `llm.request.maxTokens` 子代理 384000、主会话 1048576（wire 清单 :266）。384000 与任务背景中"deepseek-v4-flash 上下文窗口 1M"不符；该字段是请求参数（可能是输出上限或 provider 配置），与压缩阈值的实际基准（modelCapabilities.max_input_tokens）是否一致，官方仓库中未能确认——不影响本调研结论，但值得后续实测核对子代理真实上下文上限。
6. **wire 子代理无压缩记录的解释**：初查时以为"子代理不支持压缩"，深入源码后发现机制在 Agent 作用域完整装配，唯一合理解释是实测负载未到 85% 阈值（1M 窗口下 45–50 万用量仅 45–50%）。此为推断（源码实证 + 数据吻合），未做实际触发验证。
7. 本仓库 `docs/03-知识文档使用指南.md` 要求"跑完第一部分 10 条验证命令再动手"——本次为只读调研且任务边界明确（只读官方仓库 + 写 1 个产出文件），未执行该验证流程，也未调用任何 Skill（任务边界禁止）。
