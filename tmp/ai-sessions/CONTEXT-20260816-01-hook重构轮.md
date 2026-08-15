# CONTEXT-20260816-01：hook 重构轮（提交完成，重构方向已定）

> 性质：会话上下文记录（非永久保留，只作线索不作证据）。写入时间 2026-08-16（date 实测 05:34 CST 起）。
> 证据原则：本文件所有数字/状态均可在对应提交或当次命令输出中复核；引用前当次实测。

## 1. 当前状态（当次实测）

- 分支：`tmp/v9.2-work`；会话开始时 HEAD `d71272997b`（hook 收尾规划提交）
- 本会话三笔提交（git log 当次实测，2026-08-16）：
  1. `51af8ffbf8` fix: hook 修正轮收尾——Stop 多槽注入与 mjs 分派表重构（4 个 hook 文件：01-bash-guard.sh 292 行 / bash-analyzer.mjs 682 行 / test-hooks.sh 511 行 / test-stop-all-types.sh 119 行）
  2. `4c86c1de6f` docs(ai-sessions): 3 个 md（Stop 注入方案 140 行 / mjs 重构方案 111 行 / 完整手册 366 行）
  3. `de1a3187cb` tmp: 旧版 366 用例行为对照基线（497 行）
- 测试当次实测：test-hooks.sh 350 PASS / test-stop-all-types.sh 25 PASS / test-stop-event.sh 9 PASS，全 0 FAIL；node --check 语法 OK
- hooks 目录工作区已干净；仓库其余未提交改动（.config/AGENTS.md/docs 等）与本轮无关，未动

## 2. 方案 vs 实现对照评估结论（审计视角，已读全）

mjs 重构方案（分派表 + 统一 ctx + 阶段化）↔ 实现：**结构承诺全部兑现**（COMMAND_RULES 465-480 行、6 judge 统一签名、6 阶段统一签名、ctx 633 行与方案逐字一致、350 用例验证行为零变化）。发现 3 处偏差均无害或更优：
1. 方案 ctx.name=name，实现 ctx.name=base（basename）——实现更正确（/sbin/reboot 归一）
2. 方案"hasBareRedirect 传 ctx"，实现直接删死分支（461-463 行注释）——更简洁，语义一致
3. judgeCodeExec 内 hasSubstitution 检查与阶段一重复——冗余无害，可优化点非缺陷

Stop 注入修正方案 ↔ 实现：全部兑现（record_veto 追加写+cmd 字段、Stop 多记录消费+异会话保留、审计式四段消息逐字一致）；实现比方案多空 session 防御。

**发现的问题（诚实声明）**：`20260816-hook与mjs完整手册.md` 滞后于实现——5.4 主流程仍写旧行号（423-587）、8.1 加规则指引"主流程分派处（467-473 行）挂接"（现为 COMMAND_RULES Map 定义区）、12 节速查行数全是重构前数字。交接笔记声称"手册已同步 mjs 重构描述"不实——只同步了 Stop 多槽，mjs 分派表/阶段化未同步。**本手册待同步（重构轮内做，仅 tmp 文件不需用户确认）。**

## 3. 用户决定（2026-08-16 当次）

1. **重构方向**：mjs 结构已对（分派表+阶段化），重做重点 = 测试三合一 + 语义分类展开 + 手册同步；mjs 只做冗余标注等小修，不结构重写
2. **不再使用 AskUserQuestion 工具**（用户明确："不要再用askquestion了"）——不确定项直接在回复中说明，带答案和选项，由用户自由回复
3. **文档同步暂不动**（AGENTS.md 第 9 节 / docs/01 7.2 / docs/03 第十部分）——本轮不碰正式文档，另开轮次经用户确认

## 4. 本轮重构计划（按用户授权执行）

1. ~~**测试三合一**~~（2026-08-16 已执行）：test-stop-event.sh（9 用例）+ test-stop-all-types.sh（25 用例）合并进 test-hooks.sh（当前 511 行 384 用例，341 判定 + 9 协议 + 34 Stop 段），Stop 相关作为独立段；两独立文件保留在 hooks 目录待归档裁决（删除需用户确认，历史版本已存档 git）
2. ~~**测试矩阵语义分类展开**~~（2026-08-16 已执行）：13 组用例全部补形态维度覆盖注释（九维：短选项/长选项/粘连/空格/绝对路径/环境前缀/管道/包装器/引号），盲区登记在手册第 11 节第 5 条
3. ~~**手册同步**~~（2026-08-16 已执行）：20260816-hook与mjs完整手册.md 头部行数声明/架构图/4.2-4.4 行号（198-213/214-219/224-227）/5.3 的 478 行引用/5.4 主流程改为分派表+阶段化描述（615-673 行）/7.5 基线 384/8.1 加规则指引改为 COMMAND_RULES 加表项/8.3 常量区 33-34 行/11 节待办更新/12 节速查行数，全部与当前实现一致
4. **遗留裁决（不动，登记）**：curl -o && sh 候选规则（当前 allow 待裁决）、git push --dry-run=1（建议保持）、permission deny 23 条死配置（建议保留）、backup 正向路径真实验证（需真实备份盘）
5. **mjs 冗余标注**：judgeCodeExec 内 hasSubstitution 检查（365-368 行）与阶段一 judgeSubstitution 重复——冗余无害（hit 只在 null 时写入），按行为零变化原则未改代码，登记为可优化点非缺陷

## 4.5 重构执行状态（2026-08-16 深夜）

- test-hooks.sh 三合一 + 语义分类注释后当次实测：**384 PASS / 0 FAIL**
- **Stop 缺陷修复（用户消息 "Blocked by Stop hook" 触发审计，2026-08-16）**：
  - 根因链：官方 runner.ts:113 在 reason 为空时注入固定 `Blocked by Stop hook`；wire 实证 **23 条**；两个自身缺陷——① matched=1 在窗口检查外置位（超窗口 → exit 2 空 stderr）；② `printf '%b'` 破坏 JSON 转义（`\\`→`\` 非法行永久污染）
  - 修复：matched 移入窗口内 + 超窗口静默清理（expired）+ `printf '%s'` 真实换行写回 + dirty 清理损坏行；补 7 用例
  - **跨会话污染路径修复（用户追问"有没有收到其他会话消息"触发）**：wire 精确审计发现——48 行含 "Blocked by Stop hook" 但仅 1 行是真实注入（其余是本会话审计过程引用，grep 统计口径污染）；stop_hook 注入共 11 条全为本会话内容，未收到其他会话消息；但代码层发现空 session 记录会被空 session Stop 匹配注入（历史遗留 4 条空记录实证），jq 路径补 `-n` 防御修复
  - 修复后全量测试 **393 PASS / 0 FAIL**（当次实测）
- **模板函数化重构（用户"重构是否真的完成"触发，2026-08-16 深夜）**：
  - 自查发现 Stop 分支 jq/sed 双路径各复制 4 类审计式消息模板（10 处消息头、8 组四段）——修改发散（改文案要改两处）
  - 提取为单一函数 `emit_stop_warning`（外壳 67-106 行），双路径只调用（140/170 行）；外壳 302 行（-24 行净减）
  - mjs 同步清理：judgeCodeExec 内 hasSubstitution 检查（366 行）与阶段一 judgeSubstitution（482 行）重复——死代码删除（阶段一主流程最早执行，366 永不触发）；mjs 678 行
  - 验证：393 PASS / 0 FAIL 保持（消息关键词断言验证行为零变化）；真实场景复测（dead+soft 双条注入、异会话保留）✓
- 工作区未提交：01-bash-guard.sh（302 行）、bash-analyzer.mjs（678 行）、test-hooks.sh（724 行）、20260816-hook与mjs完整手册.md、CONTEXT-20260816-01（本文件）——**提交需用户确认**
- 用户 2026-08-16 明确：不再使用 AskUserQuestion 工具；文档同步（AGENTS.md/docs 01/docs 03）暂不动
- 手册同步后当次重读：全部行号与结构描述与实现一致（Stop 段行号更新为 66-212）
- 工作区改动：01-bash-guard.sh（缺陷修复 +24 行左右）、test-hooks.sh（三合一 + 注释 + 7 新用例）、20260816-hook与mjs完整手册.md（同步）、CONTEXT-20260816-01（本文件）——**未提交**（git commit 需用户确认）
- 用户 2026-08-16 明确：不再使用 AskUserQuestion 工具；文档同步（AGENTS.md/docs 01/docs 03）暂不动

## 5. 关键路径速查

- 官方源码：`/home/rz/Openwrt Developer/kimi-code`（HEAD a23680e29）——externalHooks/ 协议、app/bashParser/、agentsMdReminder/ 唯一消费方
- 官方文档：https://moonshotai.github.io/kimi-code/zh/customization/hooks.md
- 状态文件：/tmp/kimi-hook-veto-state.json（HOOK_STATE_FILE 可隔离）
- 拦截日志：tmp/ai-sessions/hook-拦截日志.md（HOOK_LOG_FILE 可隔离）
- 备份盘：/media/rz/284A-3698/repo-backups-0802
- 权威历史：tmp/ai-sessions/20260814-hook工具与变更历史.md

## 6. 下会话起点

- 分支 tmp/v9.2-work，HEAD 应为 `de1a3187cb`（三笔提交后）
- 若测试三合一已做：test-hooks.sh 含 Stop 段；若未做：从本文件第 4 节计划继续
- 重构完成判定归用户；提交前调用 Skill(skill="01-commit-message")；删除性操作（删 test-stop-event.sh 等）需用户确认+备份
