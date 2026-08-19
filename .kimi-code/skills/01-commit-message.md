---
description: 任何 git commit 前核对 message 类型前缀、scope、可用描述。
type: inline
whenToUse: 即将执行任何 git commit 时（含 -m、--amend 等全部形态）。
---

按以下顺序核对 message（核对顺序与书写顺序一致：先定类型，再写标题，再写摘要，最后核对场景规则）：

1. **类型前缀**：以下清单是已登记前缀。第一次使用清单外的新前缀时，先把前缀名与定义登记进本清单和 docs/01-rules.md 第 5.1 节，登记后再使用——前置登记是强制动作，前缀清单不写死、随登记扩展：
   - `docs:` 文档改动
   - `fix:` 代码修复
   - `tmp:` 工作区临时记录（只在 `tmp/vX.Y-work` 或 `tmp/ai-sessions/` 使用，不进 `main`）
   - `hooks:` 钩子脚本与相关改动（`.kimi-code/hooks/`）
   - `dts:` 设备树改动（`.dts` / `.dtsi` 文件）
   - 阶段前缀 `vX.Y:`——X 是阶段主版本号，对应当前工作区 `tmp/vX.Y-work` 的名字；Y 是该阶段内的子批次序号。例：当前阶段为 v9.2（工作分支 `tmp/v9.2-work`），阶段性汇总提交写 `v9.2:`。不要照抄示例中的号码——以当前工作区目录名的号码为准。
   - **scope（范围，可选）**：类型后括号内的领域标注，格式 `类型(范围): 主题`——scope 回答"这笔提交动的是仓库哪一块"。结构示例：`fix(hooks): curl/wget 外发判定改参数级` 中，`fix` 是类型，`(hooks)` 是 scope（改动落在 `.kimi-code/hooks/`），冒号后是主题。使用规则：改动集中于一个子域时标注主要域（如 `fix(hooks):`、`docs(ai-sessions):`）；跨域或全域性改动省略不写。scope 名取对应领域的目录名或既有惯例名（hooks、ai-sessions），不新造词。

2. **标题与摘要分开写**：
   - 标题（提交信息第一行）：类型前缀 + 单句主题，说明做了什么，不超过约 50 个字符；不在标题中罗列细节清单。
   - 摘要（提交正文）：写具体内容——改了哪些文件或节、为什么改、影响面、验证方式；每条事实一行。用 `git commit -m "标题" -m "摘要"` 分两段写入。
   - 判断标准：标题让读者决定要不要细看；摘要让读者不看 diff 也知道改了什么、为什么改、凭什么这样改。

3. **AI 会话归档与过程记录**（`tmp/ai-sessions/` 下的 CONTEXT、日记、过程记录类内容）的提交去向：同 02-context-archive skill 的"提交到工作区分支"条——默认提交到当前 `tmp/vX.Y-work` 分支，用户明确要求不提交时才只保留在工作区。

4. **代码变更**：commit message 引用相关文件路径或主题。

5. **删除性 commit 的 4 字段**（删除 / 废弃 / 重命名 / 迁移意图的 commit 必含）：
   - 时间（YYYY-MM-DD）
   - 原因
   - 影响（受影响文件 / 下游引用）
   - 备份位置（备份 tar 路径）

6. **这些描述需要改写**：
   - `update`（含义模糊）
   - `chore: cleanup`（写出清的是什么）
   - `docs: backup at X% context`（用 `docs(ai-sessions):` 加事实）
   - 末尾「依据：用户『xxx』」格式——用户依据应写入提交正文的"为什么改"部分，作为决策来源说明；不以末尾固定格式附带
   - 自造的字母+数字代号（详见 docs/01-rules.md 第 7.2 节）
   - 仪式型（formulaic）词（详见 docs/01-rules.md 第 7.1 节）

7. **分支约束**：
   - `main` = 主分支，只接收上游变更的拉取同步，不执行合并——本地改动不合入 `main`，不 merge `tmp/vX.Y-work` 进 `main`，保持 `main` 线性（单人仓库、单设备适配，无合入管理需要，详见 docs/01-rules.md 第 5.2 节）
   - 破坏性操作前成功执行 `bash backup-repo.sh`（详见 docs/02-engineering.md 第 1.4 节）
   - 只从 origin 拉取，不向 origin 推送（详见 docs/02-engineering.md 第 1.3 节）

不确定该用哪种类型时先暂停并询问用户，确认后再写 commit。
