# 子代理 5 发现 — pre-nuclear 仓库独有文档剩余价值

> 生成日期：2026-07-10
> 目标仓库：`/home/rz/Openwrt Developer/mt798x-6.6-mtwifi-pre-nuclear-20260619/`
> 对比基线：rewrite 仓库 `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/`

---

## 首要背景：所有 DeepRead 文件仅 pre-nuclear 独有

rewrite 仓库的 `docs/archive/` 目录结构完全不同——它只有 `bugs/`、`research-v8.1/`、`research-v9.2/` 三个子目录。pre-nuclear 的 9 份 `CLOSED_*` 和 6 份 `MTK_*` DeepRead 报告**在 rewrite 仓库中全部不存在**。这意味着主助手通过其他途径（直接读源码、子代理派单）获取了这些 DeepRead 的知识精华，但原始报告文档本身是唯一存档。

此外 `references/` 目录下 4 篇 kimi-code CLI 内部研究文档也是 pre-nuclear 独有。

---

## 1. hook-design-2026-06-19.md — kimi-code Hook 机制协议与设计

这条路径：`docs/archive/hook-design-2026-06-19.md`

### 1.1 Hook 协议细节（行 19–30）

hook 脚本通过 stdin 接收 JSON，**无环境变量注入**、无命令行参数。JSON 包含 `hook_event_name`、`session_id`、`cwd`；PreToolUse 额外含 `tool_name`、`tool_input`（完整对象）、`tool_call_id`。输出协议三层分支并存：
- **exit 2** → block，`stderr.trim()` 作为 reason 显示给 AI
- **exit 0 + stdout JSON** `{hookSpecificOutput:{permissionDecision:"deny", ...}}` → block
- **其他**（exit 0 无 JSON / 异常退出码 / 超时 / spawn 错） → **fail-open**（allow）

这是主助手可能不知道的刚性拦截细节。已知主助手知道 debugfs reset mode 0444、IRQ mask 泄漏等问题，但 hook 协议是操作模型的元机制，不在那些技术发现的范围之内。

### 1.2 matcher 是 JS 正则，有陷阱（行 32–33）

`new RegExp(pattern).test(matcherValue)` 调用，空字符串匹配全部。`Bash` 会子串匹配误中 `BashOutput`/`BashKill`，必须用 `^Bash$` 锚定。`Bash(git push*)` 不合法——字面括号被当作正则分组。命令过滤必须在脚本内部做。

### 1.3 超时行为（行 35–36）

默认 30s，可配 1–600s 整数。**超时是 fail-open（allow）**，不是 block。脚本目标 < 2s。

### 1.4 多 hook 调度（行 38–39）

所有匹配 hook 用 `Promise.all` 并行跑、不短路；全部跑完再聚合 block 结果，按 TOML 插入顺序取第一个 block 输出。

### 1.5 配置范围——用户全局独占（行 42）

只有 `~/.kimi-code/config.toml`（user-global），**无项目级 hook config**。脚本必须读 stdin 的 `cwd` 字段做自门控。

### 1.6 两个已实现的 hook 脚本（行 67–86）

**skill-edit-guard**（行 68–73）：拦截 `^(Edit|Write)$` 对 `.kimi-code/skills/` 下 `SKILL.md` 的写入。deny reason 要求 AI 先 invoke skill-author 做机械检查并显式声明。

**destructive-bash-guard**（行 75–86）：拦截 `^Bash$` 中匹配高危正则的命令——`git filter-branch`、`git push --force`、`git reset --hard`、`git branch -D`、`git tag -d`、`rm -rf`（行首或 `; | &` 之后）。带 **5 分钟时间窗**（行 85–86）：扫描 `.git/refs/tags/wip/pre-*` 的 mtime，最近 5 分钟内有 tag 则放行，否则拒绝。packed-refs 有兜底：若已被 gc 打包，回退到 commit 时间（通常远旧于 5 分钟，不会误放行）。

### 1.7 已知限制（行 133–140）

- skill-edit-guard 是**软刚性**：AI 看到 deny 后只要在回复里声明 "已通过 skill-author 自检" 就能重 Edit 通过。要做硬刚性需要 hook 自己解析 SKILL.md frontmatter，未实现。
- 不覆盖所有破坏性命令——`dd if=/dev/zero`、`mkfs`、`shred`、`git checkout -- .` 均未被拦截。
- Stop hook 没做——每轮只触发一次，且 PreToolUse 已覆盖关键拦截面。

### 1.8 启用配置引用旧路径（行 117–129）

Config 示例中 hook 脚本路径写死指向 `/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-rewrite/.kimi-code/hooks/`。这与当前项目路径 `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/` **不匹配**。如果要启用 hook，必须改路径。

---

## 2. UNSHELVEABLE_ISSUES.md — 不可在本仓库处理的问题清单

这条路径：`docs/archive/UNSHELVEABLE_ISSUES.md`

### 2.1 WOCPU/WARP 固件版本锁定 —— 2024-05-23（行 31–37）

MT7988 WOCPU / WARP 固件二进制版本停留在 **2024-05-23**，公开渠道无更新。固件存放在 `package/mtk/drivers/*/src/warp_driver/warp/bin/7988_WOCPU*_RAM_CODE_release.bin`。需要 MTK SDK / 官方固件更新才能升级。

主助手已知 WOCPU 有两条加载路径，但可能不知道固件版本停滞在这一具体日期。

### 2.2 MTK 官方 feeds 未支持本设备（行 111–117）

MTK 官方 `mtk-openwrt-feeds` 未包含 TL-7DR7230 v2 的完整支持。本设备由社区/第三方维护，与本仓库自适配的 DTS/U-Boot/板级脚本配合使用。

### 2.3 用户态包版本不可控（行 119–125）

ImmortalWrt 24.10.2 release 源已是最新；kmod 源保持禁用。用户反馈包太旧无法解决——受上游发布节奏限制。

### 2.4 hostapd-utils 对 MTK 闭源驱动无效（行 127–133）

MTK `mt_wifi7` 驱动使用 WEXT 接口和私有 `mtwifi-cfg`/`iwpriv` 控制 AP，`hostapd_cli` 对 `ra0`/`rai0` 接口基本无效。已明确决定不加 `hostapd-utils`，规则写入工程文档。

### 2.5 Recovery NAND 启动导致内核 panic（行 139–145）

`recovery.itb` 写入 NAND 后启动触发 `UniEventAllStaUnsolicitHandler` 内核 panic。根因：闭源 WiFi 驱动在 recovery 环境下初始化路径与 production 不同。**已决策**：不使用 NAND recovery，通过 U-Boot TFTP 加载 `initramfs-recovery.itb` 救援。对应 ECR-6.2-006/007。

### 2.6 网页 sysupgrade 签名限制（行 155–160）

本地构建固件的签名密钥与设备中预置公钥不匹配，LuCI 网页升级校验不通过。缓解方式：`make target/install BUILD_KEY=` 取消镜像签名。

### 2.7 U-Boot TFTP 文件名前缀约定不统一（行 163–168）

不同教程对 U-Boot TFTP 启动文件名前缀要求不一致。属于操作流程/文档约定问题，不是固件 bug。

### 2.8 三条问题卡在 v8.0 未刷机验证（行 174–182）

第五节列出三条依赖刷机验证的问题：
- **U-01**（e2p/EEPROM MAC 兼容性）：preinit + hotplug 兜底是否稳定需要刷机实测
- **U-09**（warp_fw_init: print error）：需要刷机后确认是否伴随功能异常
- **U-11**（prim_ch(0) / phy_freq_adjust failed）：需要刷机后确认是否影响 5GHz 信道切换

v8.0 周期用户决定不刷机，这三条被搁置。**如果 v9.x 有刷机计划，这三条需要重新拉回跟踪**。

### 2.9 九条问题已关闭或视为噪音（行 185–196）

包括 U-02（SKU strap 已硬编码绕过）、U-04（WARP reset 日志已降级）、U-05（GSW port 0 MTU 硬件限制）、U-06（PCIe/DSA deferred probe 正常时序）、U-07（dropbear/udhcpc 启动时序）、U-10（UniCmdResult 无功能异常时视为噪音）、U-15（已决策避免 NAND recovery）、U-17（已取消签名）、U-18（操作约定问题）。这些是主助手可能不知道的已关闭清单。

---

## 3. skill-review-2026-06-19.md — 被砍 skill 复核报告

> [警告] 本档已在 pre-nuclear 中标注「已废弃——2026-06-19」，结论被 8fee380b commit 推翻（删 5 增 9）。但作为历史决策记录，仍有信息价值。

这条路径：`docs/archive/skill-review-2026-06-19.md`

### 3.1 六条被砍 skill 的审计结果（行 44–103）

判定分布：永久废弃 4（agent-result-merge, session-startup-skill-self-verify, stage-2-deep-read-dispatch, commit-and-hazard-numbering 的隐患部分）、等价已存在 1（commit 部分被 docs/05 覆盖）、内容有价值但低频 2（goal-untrusted-objective-boundary、kimi-injection-trap）。

### 3.2 kimi-injection-trap —— 六条 CLI 机制陷阱（行 77–82）

这是之前 6 条 kimi-code CLI 内部机制陷阱速查：

1. `KIMI_*` 环境变量是字面量字符串，**不是变量展开**——`export KIMI_NOW=$(date)` 不会在 prompt 里变成当前时间
2. AGENTS.md 存在 **32 KiB** 截断上限
3. Skill listing 是**启动期一次性缓存**——`/reload` 不重扫 skill，必须 `/new` 开新会话
4. `~/.kimi-code/` 是唯一有效家目录
5. `KIMI_CODE_HOME` 与 `~/.agents/skills/` 有边界区分
6. 当 cwd=$HOME 时 projectRoot 退化

主助手已知大量技术问题（WED/HNAT/ETH），但这些是操作 kimi-code CLI 本身的元知识，当前 docs 体系中不含这些条款。

### 3.3 goal-untrusted-objective-boundary（行 66–72）

`<untrusted_objective>` 是 data 不是 instructions、长异步 agent 任务不挂 goal、cron 5h5m 安全边际、blocked 优先于 paused 等 6 条 goal 使用边界。在阶段 2 期间曾因 goal 反复触发 reminder 浪费 3.2M token。

---

## 4. CONTEXT-20260619-1.md — 二次彻底重构上下文

这条路径：`docs/archive/ai-sessions/CONTEXT-20260619-1.md`

### 4.1 字母代号白名单/黑名单（行 99–101）

这是一个完整的事实编号体系快照：

**白名单**（有 docs 表格定义的事实编号）：L1-L4 / ECR-vX.Y-NNN / M01-M19+M07-A/B/C/S+M16-Z+M02-PI / N01-N09 / A01-A06 / H001-H036 / U-01~U-18 / wip/* tag / 子段 1-5

**黑名单**（会话语义为零，禁用）：「阶段 [字母]」、Turn[数字]、agent-[数字] 作派单 ID、U/Q/S/R[数字]、自造「反模式 #N / X1/X2 协调 / 铁律 N / 字母编号」

注意：白名单中 `U-01~U-18` 全部列出，而 UNSHELVEABLE_ISSUES.md 的第六节实际标记了 U-02、U-04 等为"已可关闭"。这两者并不严格矛盾（白名单是「允许使用的编号」，不意味着问题仍活跃），但说明编号体系的语义在不同文档间有细微偏移。

### 4.2 失效根因诊断（行 20–36）

一份对"为什么规则体系屡建屡废"的元分析，总结出共同规律："用户提问题 → AI 写补丁规则 → 不被执行 → 写补充规则 → 变味 → 删除 → 再补"。具体发生在 8fee380b 前后的 22 个 commit 中（行 22–30）：

- `e1af1451` (06-19 02:39)：第三次封盘
- `c2f3f0db`：大重构重置 docs 并删 514 行 + 190 行
- **重置后无护栏** → 同日 22 个 commit：加 11 skill → 又加 5 skill → 删 5 增 9（一日三写 skill 体系）；加铁律 6 后立刻撤销；6 个 P0/P1/P2 死链修复 commit；加 hooks 353 行；加被砍 skill 复核报告 137 行；最后清理自己造的口癖

已知主助手见过 WED/HNAT 等具体技术问题，但这一份是操作层面的元级诊断——为什么 AI 总是滚雪球加规则。

### 4.3 新增护栏（行 38–45）

五条核心禁令 + 失效根因诊断写入 docs/03 + 字母代号白/黑名单 + skill-author 禁词（「黄金法则」「N 句话总结」等仪式型词明令禁止）+ skill-author 触发面 ≥3 且 ≤30 行上限。

### 4.4 当前 9 个 skill 列表（行 107）

按字典序：`branch-policy` / `code-change-docs-sync` / `commit-message` / `context-archive` / `delegate-to-agent` / `pre-destructive-snapshot` / `safe-pkill` / `skill-author` / `upstream-pull-only`。

### 4.5 仍未做的事（行 113–115）

1. 9 个 skill 是否进一步精简（code-change-docs-sync 可合并进 commit-message？）——保留 9 个因触发条件独立
2. docs/06 两段式结构（工程规则 + Kimi Code CLI 使用规则）是否再精简（当前 290 行）
3. hooks 是否启用进 `~/.kimi-code/config.toml`——脚本与测试已就绪，启用方法在 hook-design §6

---

## 5. references/ —— 四篇 kimi-code CLI 内部研究文档（预读结论）

rewrite 仓库的 `docs/archive/` 下没有等价的 `references/` 目录。四篇文档位于 `docs/archive/references/`：

- **kimi-cli-binary-analysis.md**（530 行）：kimi 二进制是 Node.js SEA（Single Executable Applications），130 MiB，未 strip（含完整 `.symtab`/`.strtab`/`.debug_info`）。System prompt 由一段 14.4 KiB Nunjucks 模板在运行时渲染，注入 9 个 `KIMI_*` 占位符。共 97 个 `KIMI_*` 环境变量旋钮。同目录附带 `rg`（ripgrep 5.4 MB）和 `fd`（4.1 MB）打包工具链。
- **agents-md-injection-strategy.md**（399 行）：AGENTS.md 自动注入机制与实施策略。
- **kimi-skill-official-docs.md**（410 行）：官方文档汇总（Skill 系统 + AGENTS.md）。
- **kimi-skills-second-opinion.md**（491 行）：Agent Skills 系统深度分析——文件格式、目录结构、三种 type（prompt/inline/flow）、同名冲突规则（子目录优先）、作用域体系、用户作用域 > 项目作用域 > 系统作用域优先级。

这四篇是纯 CLI 元级研究，与 MTK WiFi/ETH 技术发现正交。主助手若后续需要深入理解 kimi-code CLI 的内部行为（特别是注入机制和 skill 系统边界），pre-nuclear 的 `references/` 目录是最完整的资料源。

---

## 6. 发现冲突与补充

### 6.1 hook 配置路径与当前仓库不匹配

hook-design.md 的 §6 启用配置（行 117–129）写死指向 `/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-rewrite/`，而当前项目在 `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/`。如果要启用 hook，路径需要更新。

### 6.2 九条 U-XX 问题已关闭但白名单仍包含全量

UNSHELVEABLE_ISSUES.md 第六节（行 185–196）列出 9 条已关闭的问题（U-02、U-04、U-05、U-06、U-07、U-10、U-15、U-17、U-18），而 CONTEXT 的字母代号白名单（行 99）仍笼统列出 U-01~U-18。白名单只说"允许使用这些编号"，不区分活跃/关闭，但若主助手按白名单检索 `U-XX`，可能误以为 `U-18` 仍是活跃问题。

### 6.3 skill-review 被废弃本身就是一个历史事实

skill-review 标注「已废弃」的原因是 8fee380b 删 5 增 9 重写了整个 skill 体系。但该文档的六条 skill 审计逻辑（判定为"永久废弃 4 / 等价已存在 1 / 内容有价值但低频 2 / 应恢复 0"）在废弃时点上仍是正确的。这不构成矛盾，而是工程历史的准确记录——**知道什么被废弃和为什么被废弃，本身有价值**。

### 6.4 DeepRead 报告的仓库漂移

pre-nuclear 有全部 15 份 DeepRead 报告，而 rewrite 仓库的 `docs/archive/` 下只有 `bugs/`、`research-v8.1/`、`research-v9.2/`。这意味着如果主助手需要回查任何 DeepRead 的原文（而不是结论），**原文只在 pre-nuclear 仓库**。报告清单：

| 文件 | 行数 |
|------|------|
| `CLOSED_LUCI_APP_MTWIFI_CFG_DeepRead_2026-06-18.md` | ~ |
| `CLOSED_WIFI_HWIFI_FRAMEWORK_2026-06-18.md` | ~ |
| `CLOSED_WIFI_MT7992_HWIFI_DeepRead_2026-06-18.md` | ~ |
| `CLOSED_WIFI_WED_DeepRead_2026-06-18.md` | 630 |
| `CLOSED_WLAN_HWIFI_BUS_DeepRead_2026-06-18.md` | ~ |
| `CLOSED_WLAN_HWIFI_MCU_DeepRead_2026-06-18.md` | ~ |
| `CLOSED_WLAN_HWIFI_PCI_DMA_DeepRead_2026-06-18.md` | ~ |
| `CLOSED_WLAN_HWIFI_PCI_DMA_RX_HOTPATH_DeepRead_2026-06-18.md` | ~ |
| `MTK_AP_Data_Path_Offload_Panorama.md` | ~ |
| `MTK_ETH_SOC_DeepRead_2026-06-18-段①架构数据通路复位.md` | 846 |
| `MTK_ETH_SOC_PatchIndex_2026-06-18.md` | ~ |
| `MTK_HNAT_DeepRead_2026-06-18.md` | ~ |
| `MTK_PPE_A_DeepRead_2026-06-18.md` | ~ |
| `MTK_Switch_QoS_Tools_Research.md` | ~ |
| `MTK_Wifi_Firmware_Research.md` | ~ |

---

## 7. 超出范围但值得关注

### 7.1 pre-nuclear 整库可作为"原始档案"定位

主助手如果后续遇到「我记得在某个 DeepRead 报告里见过……但 rewrite 仓库里找不到」的情况，答案就是：**原文在 pre-nuclear**。所有 DeepRead 报告、skill-review、三次重构成因诊断的完整过程记录，只存在于这个仓库。

### 7.2 三条依赖刷机的搁置问题需要关注

UNSHELVEABLE_ISSUES.md 第五节的三条问题（U-01 e2p MAC、U-09 warp_fw_init error、U-11 prim_ch(0)）被搁置的原因是 v8.0 没有刷机。如果 v9.x 周期有刷机计划，这三条需要重新拉回跟踪。

### 7.3 kimi-code CLI 二进制分析报告可能在调试注入问题时有用

pre-nuclear 的 `references/2026-06-18-kimi-cli-binary-analysis.md` 是唯一一份对 `/home/rz/.kimi-code/bin/kimi` 二进制进行实际逆向分析的文档。如果后续遇到 kimi CLI 的注入/渲染/行为异常，这篇 530 行的报告包含完整技术细节（Node.js SEA 架构、system prompt 模板位置、9 个 KIMI_* 占位符注入流程）。这是一份独特的知识资产，rewrite 仓库没有等价物。

---

## 检查清单

| 要求 | 状态 |
|------|------|
| 目标文档 1: hook-design-2026-06-19.md | 全文 146 行已读 |
| 目标文档 2: UNSHELVEABLE_ISSUES.md | 全文 197 行已读 |
| 目标文档 3: skill-review-2026-06-19.md | 全文 145 行已读 |
| 目标文档 4: CONTEXT-20260619-1.md | 全文 129 行已读 |
| DeepRead 版本比对 | 确认 pre-nuclear 全部独有，rewrite 无 |
| 每个发现标注了文件:行号 | 已完成 |
| 零编号/零代号/零缩写 | 报告中已避免 |
| "超出范围但值得关注"单独列一节 | §7 |
| 发现冲突单独标记 | §6 |
