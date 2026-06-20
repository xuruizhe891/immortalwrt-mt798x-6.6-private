---
name: cross-ref-sync
description: 改 docs/01-rules.md 任何 § 编号 / SKILL.md 关键字面 / hook stderr 字符串前，先 grep 跨档引用列出所有需同步位置。
type: inline
whenToUse: 即将 Edit/Write docs/01-rules.md 中改动 § 编号或节标题；即将改任何 SKILL.md 的 frontmatter（name / description / whenToUse）；即将改 .kimi-code/hooks/*.sh 中 stderr 字符串里出现的 docs 路径或 § 编号；改 docs/00-README.md ~ docs/04-upstream-sync.md 中互相引用的节标题。
---

跨档引用漂移是本仓的高发故障（已实证 2 处死链：一个 SKILL.md 引 docs/01 §10 不存在；hook 提示文本含 "≤30 行" 已废）。改之前必扫，改之后再扫。

**改之前 3 步**：

1. **抓引用方向**：你要改的字面值是「被引用」（如 docs/01 §6 标题）还是「引用方」（如 SKILL.md 里写的 "docs/01-rules.md §6"）。被引用方改 → 引用方全部要跟。引用方改 → 单点。

2. **grep 全仓引用**：
   ```bash
   grep -rnE '<旧字面或 §N>' docs/ .kimi-code/ 2>/dev/null
   ```
   把命中清单贴出来给自己看。例如改 docs/01 §6 标题 → grep `'docs/01-rules.md §6|§6\b'`；改 SKILL.md 名 → grep `'<旧 skill 名>'`。

3. **列同步清单**：每条命中写一行「文件:行号 旧字面 → 新字面」。手抄一遍，避免漏。

**改的时候**：

4. 一次 commit 改完所有命中。不要拆「改主文件 + 后续补改引用」两次 commit——拆开就漏。

**改之后**：

5. 再 grep 一遍同样 pattern，确认 0 命中（被改全的旧字面）或仅命中预期保留点。
6. 跑 `bash .kimi-code/hooks/test-hooks.sh`（如果改的是 hook 相关 stderr 字符串）。

**典型死链类型**：

- SKILL.md 里写 `docs/01-rules.md §<不存在的编号>`：rules 重排后死链
- SKILL.md 里写 `<别的 skill 名> §<编号>`：别的 skill 没有 § 编号体系
- hook stderr 里写 `≤<硬数字>`：rules 改后过时
- docs 互引节标题：节改名后死链

**禁止**：在不查引用的情况下改 docs/01-rules.md 的节编号；在不改主文件的情况下"先把 SKILL 引用同步好"。两种顺序都会让仓库进入不一致中间态。
