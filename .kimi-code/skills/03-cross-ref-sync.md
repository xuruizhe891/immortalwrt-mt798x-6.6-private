---
description: 改 docs/01-rules.md 任何节编号 / SKILL.md 关键字面（literal）/ hook stderr 字符串前，先 grep 跨档引用列出所有需同步位置。
type: inline
whenToUse: 即将 Edit/Write docs/01-rules.md 中改动节编号或节标题；即将改任何 SKILL.md 的 frontmatter（name / description / whenToUse）；即将改 .kimi-code/hooks/*.sh 中 stderr 字符串里出现的 docs 路径或节编号；改 docs/01-rules.md / docs/02-engineering.md / docs/05-research/*.md / docs/06-device/*.md 中互相引用的节标题。
---

跨档引用漂移是本仓的常见问题。例如本仓库历史上曾出现 2 处失效链接：一个 SKILL.md 引用 docs/01 第 10 节，但该节已不存在；某个 hook 提示文本含 "≤30 行"，该阈值已过时。改之前必须扫描，改之后再扫描。

**改之前需要执行的基础 3 步**：

1. **确定引用方向**：你要改的字面值（literal）是「被引用」（如 docs/01 第 6 节标题）还是「引用方」（如 SKILL.md 里写的 "docs/01-rules.md 第 6 节"）。被引用方改 → 引用方全部要跟。引用方改 → 单点。

2. **grep 全仓引用**：
   ```bash
   grep -rnE '<旧字面（literal）或第 N 节>' docs/ .kimi-code/ 2>/dev/null
   ```
   列出匹配清单供核对。例如改 docs/01 第 6 节标题 → grep `'docs/01-rules.md 第 6 节|第 6 节\b'`；改 SKILL.md 名 → grep `'<旧 skill 名>'`。

3. **列出同步清单**：每条匹配写一行「文件:行号 旧文字段（literal） → 新文字段（literal）」。手动抄写一遍，确保不遗漏。

**改的时候**：

4. 一次 commit 改完所有匹配。把主文件和引用方放在同一次 commit，确保引用同步生效。

**改之后**：

5. 再 grep 一遍同样 pattern，确认 0 匹配（被改全的旧字面（literal））或仅匹配预期保留点。
6. 跑 `bash .kimi-code/hooks/test-hooks.sh`（如果改的是 hook 相关 stderr 字符串）。

**典型失效链接类型**：

- SKILL.md 里写 `docs/01-rules.md 第 <不存在的编号> 节`：rules 重排后失效
- SKILL.md 里写 `<别的 skill 名> 第 <编号> 节`：skill 文件不设节编号
- hook stderr 里写 `≤<硬数字>`：rules 改后过时
- docs 互引节标题：节改名后失效

**必须**：改 docs/01-rules.md 的节编号前先查所有引用；同步 SKILL 引用时连同主文件一起改。两个文件未同步更改会导致仓库规则进入不一致中间态。
