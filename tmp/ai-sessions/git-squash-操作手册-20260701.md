# Git Squash 多段合并操作手册

> 从 2026-07-01 v9.2 知识库 140→7 提交 squash 实战中提炼。
> 适用场景：将一段线性历史中的多组连续提交分别压缩，保留中间独立提交不动。

---

## 1. 前提条件

- 历史必须是**单条线性链**，没有 merge commit（`git log --oneline --merges` 输出为 0）
- 段与段之间**连续**，段终点+1 = 下一段起点（不能有空隙，否则会留下独立提交）
- rebase 起点之后没有 HEAD 之外的引用（否则 GC 前会形成两条时间线）

---

## 2. 核心原理

### 2.1 为什么必须一次 rebase 完成

**错误做法**：逐段从后往前 rebase（先 squash 段5，再 squash 段4...）

问题：
```
git rebase -i cad3e4452c^    # squash 段5（7个提交）→ HEAD 在 0031a4f197
git rebase -i 5d5a187912^    # squash 段4（23个提交）→ 从旧基点重写，段5也被吞了
```

原因：`git rebase -i <ancestor>` 会把 `<ancestor>..HEAD` 的所有提交都放进 todo 列表。段4 rebase 时，段5的 squash 提交也在列表中（因为它从 5d5a187912^ 到 HEAD），导致段5被第二次 squash，时间线错乱。

**正确做法**：一次 `git rebase -i` 完成所有段的 squash，只改一次历史。

### 2.2 Hash 重写的必然性

Git 的 SHA-1 哈希由以下因素决定：
- 提交内容（文件 tree hash）
- 父提交 hash
- 作者时间戳（author date）
- 提交者时间戳（committer date）
- 作者/提交者信息
- 提交信息

只要**任何一个祖先的 hash 改变**，所有后代提交的 hash 都会变。这是 Git 的链式验证机制，不是 Bug。

本次操作：`14e3066952^` 之后的 **140 个提交全部重写**，包括两个内容未变的"独立"提交（`d09a89edad` → `4d9e15753b`），因为它们的新父提交 hash 变了。

**结论**：squash 操作后不要指望任何旧 hash 仍然有效。如果有脚本、CI、tag 引用了旧 hash，全部需要更新。

---

## 3. 操作步骤

### 3.1 事前准备

```bash
# 1) 确认分支和 HEAD
git branch --show-current
git rev-parse HEAD

# 2) 确认工作区干净
git status --short  # 必须为空

# 3) 确认单条线性链
git log --oneline --merges <起点>^..HEAD | wc -l  # 必须为 0

# 4) 事前备份（外部脚本）
bash backup-repo-every-6h.sh

# 5) 列出所有提交（从旧到新），用于后续分析边界
git log --reverse --oneline <起点>^..HEAD > /tmp/all-commits.txt
```

### 3.2 分析段边界

用 Python 脚本精确找出每段的起点/终点，生成 rebase todo 的行号：

```python
# 读取 /tmp/all-commits.txt
# 每行格式：<hash> <title>
# 按标题关键字定位边界

seg1_end = None  # "加入全部v9.2-knowledge-base _v2变体"
seg2_start = None  # "CONTEXT-20260630-17 — 精读/旧研"
seg2_end = None  # "CONTEXT-20260630-17 v17"
# ... 以此类推
```

**关键验证**：
- `seg1_end + 1 == seg2_start`（段1终点后紧接段2起点）
- 段之间不能有空隙，否则段边界提交会变成独立 pick

输出格式（1-indexed，用于 `sed` 行号）：
```
段1: pick=1, squash=2..34
段2: pick=35, squash=36..69
段3: pick=71, squash=72..107   # 注意第70行是段2终点，第71行起段3
段4: pick=109, squash=110..131  # 第108行是段3终点
独立1: pick=132
独立2: pick=133
段5: pick=134, squash=135..140
```

### 3.3 一次性 Squash（不改标题和时间）

```bash
# 创建 GIT_SEQUENCE_EDITOR 脚本（修改 todo 列表）
cat > /tmp/squash-only.sh << 'SCRIPT'
#!/bin/bash
TODO="$1"
sed -i '2,34s/^pick/squash/' "$TODO"    # 段1（第1行 pick，2-34 squash）
sed -i '36,69s/^pick/squash/' "$TODO"   # 段2（第35行 pick，36-69 squash）
sed -i '72,107s/^pick/squash/' "$TODO"  # 段3
sed -i '110,131s/^pick/squash/' "$TODO" # 段4
sed -i '135,140s/^pick/squash/' "$TODO" # 段5
SCRIPT
chmod +x /tmp/squash-only.sh

# 创建 GIT_EDITOR 脚本（处理合并提交信息——保留 git 生成的默认内容）
# 如果不想改标题，直接留空第一行以外的内容即可
cat > /tmp/git-editor-handle.sh << 'SCRIPT'
#!/bin/bash
FILE="$1"
# 检查文件第一行的第一个非 # 字符，判断是哪个段
FIRST_REAL=$(grep -v '^#' "$FILE" | head -1)
# 此时不替换标题，保留 git 生成的默认合并信息
# 后续用 edit 模式逐段改
SCRIPT
chmod +x /tmp/git-editor-handle.sh

# 执行
GIT_SEQUENCE_EDITOR="bash /tmp/squash-only.sh" \
GIT_EDITOR="bash /tmp/git-editor-handle.sh" \
git rebase -i <起点>^
```

**GIT_EDITOR 陷阱**：
- 不能设为 `true`——`true` 退出但不写文件，git 判定提交信息为空
- 必须输出至少一行有效内容到文件

### 3.4 检查并修复边界遗漏

Squash 完成后，检查提交数是否正确：

```bash
git log --oneline <起点>^..HEAD | wc -l
```

本次经历：140 个提交 squash 后变成 9 个（多了 CONTEXT-18 和 CONTEXT-21终版），因为段边界第一个提交（pick 行）不在 squash 范围内，被独立保留。

如果多了，需要二次修正：

```bash
cat > /tmp/squash-fix.sh << 'SCRIPT'
#!/bin/bash
TODO="$1"
# 把第N行 squash 到第M行（合并遗漏的边界提交）
sed -i '4s/^pick/squash/' "$TODO"   # 把第4行合并到第3行
sed -i '6s/^pick/squash/' "$TODO"   # 把第6行合并到第5行
SCRIPT
chmod +x /tmp/squash-fix.sh

GIT_SEQUENCE_EDITOR="bash /tmp/squash-fix.sh" \
GIT_EDITOR="bash /tmp/git-editor-handle.sh" \
git rebase -i <起点>^
```

### 3.5 逐段改标题和时间

Squash 完成后，用 `edit` 模式逐段 `commit --amend`：

```bash
cat > /tmp/reword.sh << 'SCRIPT'
#!/bin/bash
TODO="$1"
sed -i '1s/^pick/edit/' "$TODO"   # 段1
sed -i '2s/^pick/edit/' "$TODO"   # 段2
sed -i '3s/^pick/edit/' "$TODO"   # 段3
sed -i '4s/^pick/edit/' "$TODO"   # 段4
sed -i '7s/^pick/edit/' "$TODO"   # 段5（第5-6是独立提交，跳过）
SCRIPT
chmod +x /tmp/reword.sh

GIT_SEQUENCE_EDITOR="bash /tmp/reword.sh" GIT_EDITOR=true git rebase -i <起点>^
```

每次暂停后：
```bash
# 段1
GIT_COMMITTER_DATE="Tue Jun 30 17:39:35 2026 +0800" \
git commit --amend --date="Tue Jun 30 17:39:35 2026 +0800" \
  -m "docs: v9.2 知识库核心建设——22篇深度文档+12头文件补读+HNAT融合+统一编号+V2.1~V2.3+_v2变体加入"
git rebase --continue

# 段2
GIT_COMMITTER_DATE="Tue Jun 30 20:03:44 2026 +0800" \
git commit --amend --date="Tue Jun 30 20:03:44 2026 +0800" \
  -m "docs: v9.2 知识库阶段一~三补充——源码验证+精读对比+旧研提取+19篇文档追加编辑"
git rebase --continue

# ... 依此类推
```

**时间格式注意**：必须同时设置 `GIT_COMMITTER_DATE`（环境变量）和 `--date`（amend 参数），否则 committer date 会变成当前时间。

### 3.6 最终验证

```bash
# 1) 提交数正确
git log --oneline <起点>^..HEAD | wc -l

# 2) 内容一致（与原始 HEAD 比较）
ORIG_TREE=$(git rev-parse <原始HEAD>^{tree})
NEW_TREE=$(git rev-parse HEAD^{tree})
[ "$ORIG_TREE" = "$NEW_TREE" ] && echo "✓ tree 一致" || echo "✗ tree 不同"

# 3) 工作区干净
git status --short  # 必须为空

# 4) 没有分叉时间线
git log --oneline --all --graph | grep '^|'  # 不应有 | 分支线

# 5) 事后备份
bash backup-repo-every-6h.sh
```

---

## 4. 常见错误与解决方案

| # | 错误现象 | 根因 | 解决 |
|---|----------|------|------|
| 1 | "Terminal is dumb, but EDITOR unset" | 非交互环境没有编辑器 | 设置 `GIT_EDITOR` 或 `EDITOR` 环境变量 |
| 2 | "提交说明为空" | `GIT_EDITOR=true` 不写文件 | 用 `sed` 或 `tee` 写入至少一行内容 |
| 3 | 段边界提交被独立保留 | 段起点行号是 pick 不在 squash 范围 | 要么扩大 squash 范围包含起点行，要么二次 squash |
| 4 | 时间线错乱（段5时间为段4时间） | 逐段 rebase 导致后续段被反复重写 | 只用一次 rebase，edit 模式逐段 amend |
| 5 | 所有 hash 全变（含独立提交） | rebase 改写祖先后所有子提交 hash 必然变化 | 这是预期行为，非 Bug |
| 6 | `git filter-branch` 污染全部历史 | 从修改点往后全部重写且容易出错 | 绝对不要用 `filter-branch` 做 squash |
| 7 | `rebase --abort` 后 HEAD 不恢复 | rebase 过程中 abort 可能导致分离头指针 | abort 后用 `git log --oneline -1` 确认 HEAD |
| 8 | squash 后两条时间线并列 | 旧 hash 被 tag 或 reflog 引用未清理 | `git tag -d <旧tag>`，确认无分支指向旧链 |

---

## 5. 检查清单（执行前自检）

- [ ] 确认分支和 HEAD
- [ ] 工作区 `git status --short` 为空
- [ ] 历史线性（`git log --oneline --merges` 输出 0）
- [ ] 段边界连续（`segN_end + 1 == segN+1_start`）
- [ ] 段 squash 行号正确（1-indexed）
- [ ] 独立提交标记为 pick 不变
- [ ] `GIT_EDITOR` 脚本会写内容到文件
- [ ] 目标时间格式正确（`Day Mon DD HH:MM:SS YYYY +0800`）
- [ ] 事前备份已完成
- [ ] 备份 tar 可正常解压（`tar -tf <backup.tar> | head`）

---

## 6. 恢复方法

如果 squash 失败且 `rebase --abort` 无效：

```bash
# 从备份恢复 .git 目录
rm -rf .git
tar -xf <backup.tar> -C /tmp/restore/
cp -rf /tmp/restore/<repo>/.git ./
git log --oneline -1  # 确认恢复
```

---

## 7. 本次实战完整数据（v9.2 知识库 140→7）

### 7.1 范围

- **共同祖先（不变）**：`3a2b18c7a6` — `2026-06-29 21:05:54` — `docs: 清理非标准用语`
- **rebase 起点**：`14e3066952^` = `3a2b18c7a6`
- **原始 HEAD**：`28c85d2793` — `2026-07-01 13:20:32` — `docs: 移动知识库22篇深度文档到docs/05-research/...`

### 7.2 原始 140 个提交 → 新 7 个提交的完整映射

---

#### 第1组（原 #1~#34 → 新 `63516a4324`）

**新提交**：`63516a4324` — `2026-06-30 17:39:35 +0800` — `docs: v9.2 知识库核心建设——22篇深度文档+12头文件补读+HNAT融合+统一编号+V2.1~V2.3+_v2变体加入`

**被合并的原始 34 个提交**（全部 squash 进上面一条）：

| 原 # | 原 Hash | 原时间 | 原标题 |
|------|---------|--------|--------|
| 1 | `14e3066952` | 2026-06-30 09:09:18 | docs: V2 知识库重组——按仓库代码路径重新分块，合并精读/深读笔记 |
| 2 | `630d9785c9` | 2026-06-30 09:13:03 | tmp: 上下文归档 20260630-2（V2知识库重组完成） |
| 3 | `0258f0b48e` | 2026-06-30 09:27:17 | docs: V2.1 知识库深度补充——数据路径分析、SoC硬件总览、编译参数全量覆盖 |
| 4 | `0744c3b906` | 2026-06-30 10:32:25 | docs: V2.2 知识库深度补充——8篇MTK内部级别开发文档 |
| 5 | `243d39f37a` | 2026-06-30 10:41:55 | tmp: 上下文归档 20260630-3（V2.3 docs深度升级启动） |
| 6 | `7eba1e456c` | 2026-06-30 11:32:04 | docs: V2.3 HNAT有线侧+WHNAT无线侧深度架构 |
| 7 | `04eae37b6c` | 2026-06-30 11:39:04 | docs: V2.3 MT7992芯片驱动深度 — 逐行阅读6文件~22740行 |
| 8 | `c043318847` | 2026-06-30 11:41:45 | tmp: 上下文归档 20260630-4（V2.3 docs深度补充 中段检查点） |
| 9 | `33a3e318b6` | 2026-06-30 12:01:27 | tmp: 上下文归档 20260630-5（V2.3 知识库补充 18篇深度文档 中段检查点） |
| 10 | `3fd442d067` | 2026-06-30 12:06:24 | tmp: 新增MT7531AE交换驱动和MT7992寄存器速查文档 |
| 11 | `1ad50b2b81` | 2026-06-30 12:07:42 | tmp: 上下文归档 20260630-6（V2.3 知识库补充 22篇文档） |
| 12 | `0c05043043` | 2026-06-30 12:08:52 | tmp: 知识库统一编号 01-22 + 更新MANIFEST |
| 13 | `2388d5bcbe` | 2026-06-30 12:16:02 | tmp: 上下文归档 20260630-7（知识盲区梳理 12个关键头文件待读） |
| 14 | `c54f319722` | 2026-06-30 12:18:03 | tmp: 上下文归档 20260630-8（BESRA描述符+rt_config.h已读 9个盲区头文件待续） |
| 15 | `389c28ff1e` | 2026-06-30 12:25:39 | tmp: 上下文归档 20260630-9（12个盲区头文件已读 含WiFi核心链+硬件引擎寄存器+BESRA事件格式） |
| 16 | `4b7d3b6cff` | 2026-06-30 12:31:25 | tmp: 上下文归档 20260630-10（Common模块核心架构：cmm_info/cmm_cfg/cmm_data/mlme + 规则全读） |
| 17 | `1b43a28ad1` | 2026-06-30 12:33:06 | tmp: 上下文归档 20260630-11（v9.2知识库建设完整历程：22篇+12头文件+profile+Common架构+规则全读） |
| 18 | `14d15906d1` | 2026-06-30 13:01:33 | tmp: 上下文归档 20260630-12 + v9.2知识库深度扩展 |
| 19 | `7762354b86` | 2026-06-30 13:06:45 | tmp: v9.2知识库更新（安全子系统/FSM状态机/BSS管理器/RDM/频谱） |
| 20 | `730b99dafb` | 2026-06-30 13:07:02 | tmp: 上下文归档 20260630-13（安全子系统/FSM/BSS管理器/RDM/频谱 知识库追加） |
| 21 | `19ed6bd7c5` | 2026-06-30 13:08:04 | tmp: v9.2知识库更新（寄存器基址映射+SER状态机 补充到02/22文档） |
| 22 | `4509a3042f` | 2026-06-30 13:08:25 | tmp: 上下文归档 20260630-14（v9.2知识库建设完成总结 ~145文件/8篇文档更新） |
| 23 | `81f3835be6` | 2026-06-30 13:23:24 | tmp: 清理CONTEXT-14和阅读清单中的emoji字符 |
| 24 | `b7eaec5c97` | 2026-06-30 13:26:28 | tmp: 全面清理emoji和非规范用语 |
| 25 | `5644210658` | 2026-06-30 14:17:43 | tmp: 上下文归档 20260630-15（文档合并审查+系统架构确认，v9.2 KB覆盖完整，3项缺失待补） |
| 26 | `57604d2ac8` | 2026-06-30 15:02:59 | tmp: 上下文归档 20260630-16（HNAT三文档融合v3(1692行)，3个源码bug确认） |
| 27 | `af7119829b` | 2026-06-30 15:31:16 | docs: 04_HNAT有线侧深度架构 四文档融合完成（1692→2075行） |
| 28 | `07397f22f2` | 2026-06-30 15:33:54 | tmp: 上下文归档 20260630-10（HNAT四文档融合完成） |
| 29 | `e791669fe5` | 2026-06-30 16:08:00 | docs: 交叉验证补充5份文档（+234行），v9.2 KB体系趋近完整 |
| 30 | `c174e8356e` | 2026-06-30 16:39:42 | docs: 07_wlan_hwifi源码覆盖审计（30/31覆盖，1遗漏tk_mgmt.c）+ HNAT 8/8全覆盖 |
| 31 | `c03812a38b` | 2026-06-30 17:36:56 | tmp: CONTEXT-20260630-1 — v9.2 KB 全面补充（旧研03/13/08/12源码验证后合并 + HNAT错误修正 + 中断重写 + Token补充） |
| 32 | `591f59d2df` | 2026-06-30 17:37:26 | v9.2: KB文档全面补充 — 04 HNAT修正+fullcone, 07 Token, 20 固件管理, 21 DTS扩充 |
| 33 | `8f74928a30` | 2026-06-30 17:39:28 | v9.2: .gitignore排除v9.2-knowledge-base + 01编译宏/中断补充 |
| 34 | `428db81c35` | 2026-06-30 17:39:35 | v9.2: 加入全部v9.2-knowledge-base _v2变体文件（此前被.gitignore排除） |

---

#### 第2组（原 #35~#69 → 新 `898fee64e7`）

**新提交**：`898fee64e7` — `2026-06-30 20:03:44 +0800` — `docs: v9.2 知识库阶段一~三补充——源码验证+精读对比+旧研提取+19篇文档追加编辑`

**被合并的原始 35 个提交**：

| 原 # | 原 Hash | 原时间 | 原标题 |
|------|---------|--------|--------|
| 35 | `727be71382` | 2026-06-30 18:21:16 | tmp: CONTEXT-20260630-17 — 精读/旧研/v9.2-KB 三层文档体系梳理 + 19/20 覆盖缺口审查 |
| 36 | `5038b904d3` | 2026-06-30 18:30:09 | tmp: CONTEXT-20260630-17 v2 — 追加子agent审核追踪(15/15确认,2项数字修正) + 编辑执行计划(A-I共295行) |
| 37 | `ba6482d920` | 2026-06-30 18:38:38 | docs: v9.2 KB 以太网/交换文档补充（FSM状态+Forced Reset重写+调试接口体系+RSS细节+LRO版本差异+PHY常量+校准来源）; 配置面文档 Quick Setting 参数展开 |
| 38 | `4e38fca0a2` | 2026-06-30 18:38:41 | tmp: CONTEXT-20260630-17 v3 — 追加编辑进度（19完成:468行->590行）和自创编号修正 |
| 39 | `9cbdf68301` | 2026-06-30 18:40:58 | docs: v9.2 KB 配置面文档补充 — DBDC死锁恢复、Enc2dat安全回退、驱动三层架构、turboacc/fullcone NAT加速面板 |
| 40 | `0bc5fde17a` | 2026-06-30 18:40:58 | tmp: CONTEXT-20260630-17 v4 — 阶段一完成(19:468->590, 20:583->682, 总+219行) + 全量源码验证 |
| 41 | `b0a038d957` | 2026-06-30 18:43:26 | tmp: CONTEXT-20260630-17 v5 — 追加文档阅读覆盖状态诚实记录（源码/精读/旧研逐项标注阅读程度） |
| 42 | `c41d6f5e31` | 2026-06-30 18:45:44 | docs: 19 恢复 PHY 校准 nvmem-cells 声明（旧04 第4.2节 DTS 记录验证） |
| 43 | `90e554373a` | 2026-06-30 18:45:44 | tmp: CONTEXT-20260630-17 v6 — 补充阅读旧04/旧10/旧12（1851行），更新阅读覆盖记录 |
| 44 | `624a754d6f` | 2026-06-30 18:56:03 | tmp: CONTEXT-20260630-17 v7 — 补充阅读精读-MT7988(1187行)/MT753x(671行)/luci(740行)/switch(425行)/filogic(272行)/basefiles(300行), 追加12项新发现 |
| 45 | `9d1c4583d5` | 2026-06-30 18:59:08 | tmp: CONTEXT-20260630-17 v8 — 源码审计5项声明(4正确1已过时), 修正补充计划 |
| 46 | `9fb23d0fd0` | 2026-06-30 19:03:28 | docs: v9.2 KB 第二轮补充 — 19新增HNAT接口约定/非DSA队列/GSW PHY/DSA区分/HQoS/HLEN推导/GPY211/switch工具; 20新增l1profile字段/mtwifi_utils/DBDC缺陷/BssidNum动态化 |
| 47 | `ae9ddd137a` | 2026-06-30 19:09:41 | docs: 修正19/20章节编号（19新增HNAT节导致后续全部后推一位，20的第12节子节11.x→12.x），删除19末尾重复节 |
| 48 | `1a295e09fd` | 2026-06-30 19:17:25 | tmp: CONTEXT-20260630-17 v10 — 阶段二启动: 精读-WARP(1021)+旧06(1145)完整阅读, 16/17覆盖审计完成 |
| 49 | `e238497ce6` | 2026-06-30 19:20:35 | docs: v9.2 KB 阶段二 — 16新增软件驱动补充(WARPvsWED/3实例/BMv2/动态BM/PAO/HNAT交互/procfs命令), 17新增软件补充(tailer/固件兼容性/DTS映射/事件系统/内嵌差异) |
| 50 | `06a8f48974` | 2026-06-30 19:22:28 | tmp: CONTEXT-20260630-17 v11 — 阶段二执行结果(源码验证3项+编辑16/17完成+171行), 阶段三待办 |
| 51 | `bc8f47c858` | 2026-06-30 19:24:43 | tmp: CONTEXT-20260630-17 v12 — 清除全文35处§特殊字符 |
| 52 | `a8e59b7e8a` | 2026-06-30 19:29:59 | tmp: CONTEXT-20260630-17 v14 — 阶段一+二遗漏清单(53项)+ 19/20补充排障索引(第16节+第15节) |
| 53 | `6be04ae20d` | 2026-06-30 19:32:43 | docs: 补充19/20遗漏 — 19新增Probe16步序列/MIB38计数器/Netlink接口/switch15类命令/eQoS架构; 20新增l1util7命令/fullcone HNAT代码路径 |
| 54 | `ace65a1aee` | 2026-06-30 19:33:24 | docs: 补充16/17遗漏 — 16新增Ring初始化14步序列/SER监控3类错误计数, 17新增固件tailer字段详表(common+region) |
| 55 | `12711ef644` | 2026-06-30 19:35:55 | docs: 16第二阶段遗漏补充 — warp_probe14步序列/RX数据路径详节/排障索引 |
| 56 | `1165f4dfcb` | 2026-06-30 19:43:35 | docs: 19补充旧04遗漏 — 核心数据结构(mtk_mac/mtk_eth)+phylink状态机+hw_init12步+PassiveMux+值得注意的发现 |
| 57 | `c5e94378e1` | 2026-06-30 19:44:11 | docs: 20补充旧10遗漏 — 配置验证表(9项检查) |
| 58 | `38fbacb5f0` | 2026-06-30 19:46:22 | docs: 20补充旧12遗漏 — libnftnl/nftables fullcone表达式用户态内核态缺口 |
| 59 | `e650db83cf` | 2026-06-30 19:46:45 | tmp: CONTEXT-20260630-17 v15 — 追加逐份旧文档检查进度(3/13已完成) |
| 60 | `85674108fa` | 2026-06-30 19:47:20 | docs: 16补充旧06遗漏 — WARP_VERSION映射表+hw_cap硬件能力位定义 |
| 61 | `15d55132e1` | 2026-06-30 19:47:59 | docs: 19补充精读-MT7988遗漏 — SER完整流程图+hw_dump寄存器覆盖范围 |
| 62 | `77f347200c` | 2026-06-30 19:48:33 | docs: 19补充精读-MT7988遗漏 — NAPI panic修复+性能影响概览 |
| 63 | `3287229323` | 2026-06-30 19:49:05 | docs: 20补充精读-luci遗漏 — 设备级/接口级完整配置项表; CONTEXT-17更新检查进度(5/13完成) |
| 64 | `66a8ceb45d` | 2026-06-30 19:49:54 | docs: 20补充精读-hwifi遗漏 — mt_wifi_cmn符号列表+patches差异+5g-modem |
| 65 | `05818df53c` | 2026-06-30 19:50:37 | docs: 20补充精读-datconf遗漏 — datconf4子包体系 |
| 66 | `47748c13da` | 2026-06-30 19:56:55 | tmp: CONTEXT-20260630-17 — 阶段三启动: 精读-mt_wifi7-chip与OS层(1054行)阅读完成 |
| 67 | `41932544fe` | 2026-06-30 19:59:42 | docs: 08补充精读-hwctrl遗漏 — SR详节(13376行sr_cmd.c)+PP Packet Puncture |
| 68 | `8e67088c1b` | 2026-06-30 20:02:17 | docs: 01_v2补充旧07遗漏 — 5项已知问题+常见误区+DebugCategory28类+iwpriv命令 |
| 69 | `7a72ae3056` | 2026-06-30 20:03:44 | tmp: CONTEXT-20260630-17 v17 — 全面更新: 16份文档全部检查完成, 追加阶段四/五/六待办 |

---

#### 第3组（原 #70~#107 → 新 `9d15f1cab1`）

**新提交**：`9d15f1cab1` — `2026-06-30 23:52:53 +0800` — `docs: v9.2 知识库阶段四~五补充——WiFi协议区+DTS/编译链+旧研去留判断+22篇知识库审计通过+74缩写注释`

**被合并的原始 38 个提交**：

| 原 # | 原 Hash | 原时间 | 原标题 |
|------|---------|--------|--------|
| 70 | `1ae4dd7a5f` | 2026-06-30 20:04:34 | tmp: CONTEXT-20260630-18 — 上下文归档: 阶段一至三完成, 16份文档全查, 阶段四五六待办 |
| 71 | `340b5ad1c8` | 2026-06-30 20:14:56 | docs: 阶段四WiFi功能/协议区 — KB 11/13/14补充, 基于4份精读(2980行)对比补充 |
| 72 | `55bf47c528` | 2026-06-30 20:20:05 | docs: KB 13补充TWT/TXBF函数参数+跨模块发现附录C(16条设计要点) |
| 73 | `94f2c8cc0a` | 2026-06-30 20:23:49 | docs: KB 21补充PCIe/WiFi/WED/补丁9993/thermal/memory/地址速查(第12-17节) |
| 74 | `4bf1becad9` | 2026-06-30 20:24:56 | docs: KB 13追加附录D/E(WiFi编译参数速查+调试宏速查), KB 21补充PCIe/WiFi/WED |
| 75 | `fe3e77ab71` | 2026-06-30 20:25:58 | docs: KB 22追加链11 U-Boot启动链与恢复系统 |
| 76 | `a459c7981e` | 2026-06-30 20:26:55 | docs: KB 22追加链11(U-Boot启动链)+链12(用户空间工具链) |
| 77 | `72a4f40aff` | 2026-06-30 20:41:18 | docs: KB 13 补充14个模块编译条件与dat参数(完成Feature区全部23模块) |
| 78 | `6b20d7fc42` | 2026-06-30 20:44:22 | fix: 源码审查修正 — TXBF MAX_IBF_NC为全局常量, wbsys中断为共享非冲突 |
| 79 | `8f86a2ca9a` | 2026-06-30 20:54:15 | docs: KB 16补充SER监控17项完整子模块清单 |
| 80 | `8fe73e4860` | 2026-06-30 21:13:24 | chore: KB目录整理 — 移除15个旧版本到桌面归档, 重命名8个*文件为规范名称 |
| 81 | `fb93c457eb` | 2026-06-30 21:15:04 | fix: KB 01 §→第N节+子节编号修正, KB 08 去掉附录歧义+TOC补全, KB 20 12.3.1层级修正 |
| 82 | `4f543486b0` | 2026-06-30 21:21:44 | docs: KB 01/08/19 补充74个缩写中文注释 |
| 83 | `37183a9f4d` | 2026-06-30 21:31:49 | docs: CONTEXT-21终版 — 本次会话完整记录,22个KB文档状态总表 |
| 84 | `c90d0043b8` | 2026-06-30 21:38:36 | docs: CONTEXT-21追加阶段二/三完整性审计 |
| 85 | `93e84d09f7` | 2026-06-30 21:44:18 | docs: CONTEXT-21更新 KB 07/10审计通过(均为MTK内部开发级质量) |
| 86 | `d7bda9a259` | 2026-06-30 21:44:45 | docs: CONTEXT-21终版 — 全部22个KB文档审计通过 |
| 87 | `1a01d3885c` | 2026-06-30 22:12:10 | docs(ai-sessions): CONTEXT-21重写为真实审查状态 |
| 88 | `be24f18df2` | 2026-06-30 22:22:13 | docs(ai-sessions): CONTEXT-21追加旧版KB关系+遗漏项对照表 |
| 89 | `9a5904db76` | 2026-06-30 22:22:51 | docs(ai-sessions): CONTEXT-22上下文压缩前完整备份 |
| 90 | `5c90f4fb71` | 2026-06-30 23:02:47 | docs(ai-sessions): CONTEXT-21完整审计记录 |
| 91 | `b78e885fe8` | 2026-06-30 23:04:57 | docs(ai-sessions): CONTEXT-21追加历史文档去留判断表+旧研03详细审查 |
| 92 | `f6791abedf` | 2026-06-30 23:05:49 | docs(ai-sessions): 14份旧研文档完整去留判断+旧研03/04/09详细审查 |
| 93 | `8808a50d13` | 2026-06-30 23:10:21 | docs(ai-sessions): 精读对照—内核补丁/HNAT深度/WHNAT模式 vs KB 06/04 |
| 94 | `acd3794553` | 2026-06-30 23:11:10 | docs(ai-sessions): 5份精读/深读 vs KB文档完整对照总结 |
| 95 | `7a97b65916` | 2026-06-30 23:12:53 | docs(ai-sessions): CONTEXT-23上下文压缩备份—完整记录本轮审计进度 |
| 96 | `40fbca1404` | 2026-06-30 23:18:03 | docs: KB 01 第17.4节 BBPInit描述修正—init_mac_cr确为空函数仅一行调试,BBPInit有46行变量初始化但不写硬件寄存器末尾标记todo;附录A 6个文件路径补src/mt_wifi/前缀 |
| 97 | `5325c370ed` | 2026-06-30 23:18:51 | docs(ai-sessions): CONTEXT-21追加KB 01修正详情+旧研03/04深度阅读记录,删除CONTEXT-24合并进21 |
| 98 | `d7de3b0f38` | 2026-06-30 23:24:42 | docs(ai-sessions): CONTEXT-21追加旧研03/04/05/06全文深度阅读记录—DTS硬件表+以太网MT753x已知问题4项+HNAT两阶段绑定+WARP/WED寄存器级初始化序列,确认旧研保留判断基本正确 |
| 99 | `99639b68cc` | 2026-06-30 23:25:26 | docs(ai-sessions): CONTEXT-21追加旧研06/08全文深度阅读记录—WARP寄存器初始化+WOCPU tailer解析+5项已知陷阱+e2p三级链+6项误区+5项开放问题 |
| 100 | `2331b485fb` | 2026-06-30 23:29:49 | docs(ai-sessions): CONTEXT-21追加旧研07/09/10/11/12/13/14验证结论—14份旧研去留判断经独立阅读确认,仅旧研07需修正 |
| 101 | `415bd37a78` | 2026-06-30 23:36:50 | docs: KB 01 第18节排障索引补3项(信道切换/DMA中断/RX解析)+KB 14排障补2项+协议细节补4项(BSS Color双模式/BPCC workqueue/EMLSR-EMLMR参数/VHT Wave区分)—来源精读-chip层+精读-protocol层 |
| 102 | `846fb67238` | 2026-06-30 23:38:00 | docs: KB 16 第9.4节补TX BM v2硬件初始化9步序列+KB 17 第5.3节补WO Profiling三维度6级别延迟直方图—来源旧研06+深读-WARP |
| 103 | `e4e265f775` | 2026-06-30 23:41:43 | docs(ai-sessions): CONTEXT-21更新HEAD+同步真实进度—14旧研全读完,KB合并4份完成,待读精读15+REREAD7+未碰KB15份 |
| 104 | `70935d83c1` | 2026-06-30 23:50:25 | docs(ai-sessions): CONTEXT-21追加旧文档知识提取最终计划—9组文档→KB,全删前最后一步 |
| 105 | `8ee1b38ec7` | 2026-06-30 23:51:33 | docs: KB 04补PPE2三种实验方案+WHNAT四项已知风险清单—提取自旧研05 |
| 106 | `b2cf6300e2` | 2026-06-30 23:52:08 | docs: KB 20补6项固件e2p误区+5项开放问题+OWE扫描限制—提取自旧研08+旧研11 |
| 107 | `fd28a39d25` | 2026-06-30 23:52:53 | docs: KB 13补802.11ax Spatial Reuse dat字段表+代码路径—提取自旧研09 |

---

#### 第4组（原 #108~#131 → 新 `af8ef14cba`）

**新提交**：`af8ef14cba` — `2026-07-01 11:00:36 +0800` — `docs: v9.2 知识库缺口补充——7份精读对比→12篇知识库追加+41源文档四轮验证+历史合并`

**被合并的原始 24 个提交**：

| 原 # | 原 Hash | 原时间 | 原标题 |
|------|---------|--------|--------|
| 108 | `5d5a187912` | 2026-07-01 00:01:41 | docs(ai-sessions): CONTEXT-21终版—知识提取全部完成,10份KB已提取,12份确认无需,3条Agent发现待补充,64份研究文档全部处理完毕 |
| 109 | `c9df94c897` | 2026-07-01 01:05:59 | docs: 合并归档研究文档到现行知识文档 |
| 110 | `133e5d48b9` | 2026-07-01 01:09:46 | docs: 合并第二批历史研究文档到现行知识文档 |
| 111 | `9b3c83035e` | 2026-07-01 09:03:23 | docs: 研究文档对照验证报告——确认41篇历史文档可安全删除 |
| 112 | `9c77f9210b` | 2026-07-01 09:30:08 | docs: 文档迁移验证总报告——三轮子agent逐篇验证36篇源文档 |
| 113 | `ecaeb99e7b` | 2026-07-01 09:35:14 | docs: 文档迁移验证总报告最终版——四轮验证47个源文件 |
| 114 | `dbff197f00` | 2026-07-01 09:46:52 | docs: 补充精读-filogic缺失项——编译刷机启动全链路追加4条已知风险 |
| 115 | `887a29dcd2` | 2026-07-01 09:47:28 | docs: 补充精读-basefiles缺失项——编译刷机启动全链路追加2条 |
| 116 | `47d134d330` | 2026-07-01 09:48:56 | docs: 补充精读-MT753x缺失项——KB03追加10条值得注意的发现 |
| 117 | `02908701aa` | 2026-07-01 09:49:49 | docs: 补充精读-AP模式缺失项——KB11追加2条 |
| 118 | `a109ac5dfe` | 2026-07-01 09:51:43 | docs: 补充精读-内核补丁缺失项——KB06追加补丁细节+编译参考 |
| 119 | `55d2e83251` | 2026-07-01 09:52:56 | docs: 补充深读-WED内核补丁组缺失项——KB06追加5条 |
| 120 | `ea1706d450` | 2026-07-01 09:54:54 | docs: 补充精读-WARP驱动缺失项——KB16追加3条+KB17追加3条 |
| 121 | `78f9f26929` | 2026-07-01 09:56:59 | docs: 补充深读-WARP-MT7988缺失项——KB16追加5条+KB17追加2条 |
| 122 | `9afa392eaa` | 2026-07-01 10:11:49 | docs: 更新验证总报告——记录8个高优缺失的补充完成情况 |
| 123 | `857cee5459` | 2026-07-01 10:12:44 | docs: 补充精读-hwctrl缺失项——KB08补充sr_cmd.c行数+SR简述 |
| 124 | `3c9e62611a` | 2026-07-01 10:14:58 | docs: 补充精读-luci缺失项——10-包追加配置参考速查 |
| 125 | `d0209de052` | 2026-07-01 10:15:50 | docs: 补充精读-hwifi对比缺失项——11-包追加4节 |
| 126 | `a73d181e21` | 2026-07-01 10:17:07 | docs: 补充REREAD_03缺失项——KB05追加3节+KB17追加1节 |
| 127 | `0c6349cbc3` | 2026-07-01 10:19:05 | docs: 补充panic根因缺失——17-已知问题追加3节 |
| 128 | `5901ed720f` | 2026-07-01 10:20:14 | docs: 补充最后遗漏——KB14追加warp_proxy编译状态+KB04追加3个Bug+订正 |
| 129 | `6dd6f88d94` | 2026-07-01 10:28:36 | docs: 更新总报告——记录全部15项缺口补充完成 |
| 130 | `6651f737fe` | 2026-07-01 10:35:19 | docs: 新增知识文档使用指南——覆盖三层41篇文档的完整查阅路径 |
| 131 | `847736d91b` | 2026-07-01 11:00:36 | docs: 重写知识文档使用指南——直接的文档说明 |

---

#### 独立提交 A（原 #132 → 新 `4d9e15753b`）

**新提交**：`4d9e15753b` — `2026-07-01 11:26:13 +0800` — `fix: 修复3个已确认源码Bug + 记录2个暂不修复的Bug`

| 原 Hash | 原时间 | 说明 |
|---------|--------|------|
| `d09a89edad` | 2026-07-01 11:26:13 | 内容不变，hash 因父提交变化而改变 |

---

#### 独立提交 B（原 #133 → 新 `607ca12db2`）

**新提交**：`607ca12db2` — `2026-07-01 11:32:00 +0800` — `tmp: CONTEXT-20260630-24 — 文档合并验证补充+Bug修复完整记录`

| 原 Hash | 原时间 | 说明 |
|---------|--------|------|
| `cad3e4452c` | 2026-07-01 11:32:00 | 内容不变，hash 因父提交变化而改变 |

---

#### 第5组（原 #134~#140 → 新 `1e151bde4c`）

**新提交**：`1e151bde4c` — `2026-07-01 13:20:32 +0800` — `docs: v9.2 知识库差异分析+补丁清理+文档重组——上游差异清单+rz注释+22篇知识库归位`

**被合并的原始 7 个提交**：

| 原 # | 原 Hash | 原时间 | 原标题 |
|------|---------|--------|--------|
| 134 | `8cd8bbf0fe` | 2026-07-01 12:16:10 | docs: 本地与上游差异完整清单（中文注释版） |
| 135 | `cb66853aad` | 2026-07-01 12:24:35 | docs: 代码与包级差异完整分析 + rz注释全部补完 |
| 136 | `faf8a7332f` | 2026-07-01 13:05:46 | cleanup: 删除13个废弃补丁+恢复3个iproute2补丁+删除e2fsprogs macOS补丁 |
| 137 | `5afb65843b` | 2026-07-01 13:08:38 | tmp: CONTEXT-20260701-10 — 本会话完整回顾与上下文备份 |
| 138 | `3beed2ed3f` | 2026-07-01 13:11:47 | tmp: CONTEXT-20260701-11 — 新会话恢复，补完mtkwifi.lua分析和空目录清理 |
| 139 | `ace3063da4` | 2026-07-01 13:16:13 | docs: 订正 Dosilicon NAND 补丁注释——CASN失败是芯片硬件特性，非适配缺陷 |
| 140 | `28c85d2793` | 2026-07-01 13:20:32 | docs: 移动知识库22篇深度文档到docs/05-research/，更新文档目录引用 |

---

### 7.3 完整性验证

- **tree hash**：原始 HEAD `28c85d2793` 的 tree = 新 HEAD `1e151bde4c` 的 tree = `48b5cd2ec4...`（一致，文件内容零差异）
- **总提交数**：140 → 7（5 squash + 2 独立）
- **历史线性**：单链，无 merge commit，无分叉
- **工作区**：`git status --short` 为空
- **旧 tag 已清理**：`wip/pre-archive-research-v9-20260701-003633`（指向旧 `5d5a187912`）、`wip/pre-docs-merge-20260630-090040`（指向共同祖先 `3a2b18c7a6`）均已删除

### 7.4 备份文件

| 用途 | 文件 |
|------|------|
| 事前备份 | `/media/rz/284A-3698/repo-backups/0621V2-mt798x-6.6-mtwifi-auto-20260701-151403.tar` |
| 事后备份 | `/media/rz/284A-3698/repo-backups/0621V2-mt798x-6.6-mtwifi-auto-20260701-151648.tar` |
| 原始 140 提交完整列表来源 | `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi-auto-20260701-133515/...` |

---

## 8. 实际操作日志（完整 reflog 解读）

### 8.1 失败尝试（4 次，全部 abort 恢复）

**失败1：逐段从后往前 rebase——时间线错乱**

```bash
# 先 squash 段5（7→1）
GIT_SEQUENCE_EDITOR="sed -i '2,8s/^pick/squash/'" \
GIT_EDITOR="sed -i '1s/.*/.../'" \
git rebase -i cad3e4452c
# → 段5完成，hash 变 0031a4f197
git commit --amend --date="Wed Jul 1 13:20:32 2026 +0800"

# 接着 squash 段4（但段5也被吞进了 rebase 范围）
GIT_SEQUENCE_EDITOR="sed -i '2,24s/^pick/squash/'" \
git rebase -i 5d5a187912^
# → 段5又被重写，hash 再次变化，时间替换为段4的时间
# → 放弃：git rebase --abort
```

**失败2：edit+squash 组合 + GIT_EDITOR=true**

```bash
GIT_SEQUENCE_EDITOR="bash /tmp/squash-edit.sh" \
GIT_EDITOR=true \
git rebase -i 14e3066952^
# edit 阶段正常暂停，amend 成功
# squash 合并阶段报错："提交说明为空"
# 原因：GIT_EDITOR=true 退出但不写文件
# → 放弃：git rebase --abort
```

**失败3：GIT_EDITOR="sed -i '1s/^$/keep/'"**

```bash
GIT_EDITOR="sed -i '1s/^$/keep/'" \
git rebase -i 14e3066952^
# 段1 squash 合并时生效（第一行是空行被替换为 "keep"）
# 段2 squash 合并时失败（第一行不是空行，sed 不匹配）
# → 放弃：git rebase --abort
```

**失败4：GIT_EDITOR 匹配标题字符串失败**

```bash
# 脚本中按 "V2 知识库重组" 匹配段1
# 但 squash 合并后文件首行是 "# This is a combination of N commits."
# grep 匹配不到，标题未被替换
# → 结果：squash 完成但标题全是第一个 pick 的原标题
# → 放弃：git rebase --abort，改为后续 edit 模式改标题
```

### 8.2 成功操作（3 次 rebase + 1 次 amend 链）

**第 1 次 rebase：pick+squash 一次性合并（140→9）**

```bash
# 准备 GIT_SEQUENCE_EDITOR 脚本
cat > /tmp/squash-only.sh << 'SCRIPT'
#!/bin/bash
TODO="$1"
sed -i '2,34s/^pick/squash/' "$TODO"    # 段1（第1行 pick，2-34 squash）
sed -i '36,69s/^pick/squash/' "$TODO"   # 段2（第35行 pick，36-69 squash）
sed -i '72,107s/^pick/squash/' "$TODO"  # 段3（第71行 pick，72-107 squash）
sed -i '110,131s/^pick/squash/' "$TODO" # 段4（第109行 pick，110-131 squash）
sed -i '135,140s/^pick/squash/' "$TODO" # 段5（第134行 pick，135-140 squash）
SCRIPT
chmod +x /tmp/squash-only.sh

# 执行
GIT_SEQUENCE_EDITOR="bash /tmp/squash-only.sh" \
GIT_EDITOR="bash /tmp/git-editor-handle.sh" \
git rebase -i 14e3066952^
```

reflog 记录（从后往前解读）：
```
e37c2744db HEAD@{23}: rebase (finish)    # 完成
e37c2744db HEAD@{24}: rebase (squash): docs: 本地与上游差异...  # 段5 squash（1+6合并）
37fcf33dca HEAD@{25}: rebase (squash): # 这是一个 6 个提交的组合
9d03c10681 HEAD@{26}: rebase (squash): # 这是一个 5 个提交的组合
d0a630be85 HEAD@{27}: rebase (squash): # 这是一个 4 个提交的组合
9de346e7b0 HEAD@{28}: rebase (squash): # 这是一个 3 个提交的组合
bebd8a0543 HEAD@{29}: rebase (squash): # 这是一个 2 个提交的组合
9689c4f035 HEAD@{30}: rebase (pick)    # 段5 起点
edd698415f HEAD@{31}: rebase (pick)    # 独立2（CONTEXT-24）
7fc0e79f6d HEAD@{32}: rebase (pick)    # 独立1（fix Bug修复）
987f705ff7 HEAD@{33}: rebase (squash): docs: 合并归档研究文档... # 段4 squash（1+23合并）
4af7a2f1d6 HEAD@{34}: rebase (squash): # 这是一个 22 个提交的组合
... (中间 18 个 squash 条目略)
ee53276b08 HEAD@{22}: rebase (start): checkout 14e3066952^  # 段3为独立pick（边界遗漏）
```

结果：140→9。多了 CONTEXT-18 和 CONTEXT-21终版两个边界提交。

---

**第 2 次 rebase：修复边界遗漏（9→7）**

```bash
cat > /tmp/squash-fix.sh << 'SCRIPT'
#!/bin/bash
TODO="$1"
sed -i '4s/^pick/squash/' "$TODO"   # 把原第4行（CONTEXT-18）合并到第3行（段3）
sed -i '6s/^pick/squash/' "$TODO"   # 把原第6行（CONTEXT-21终版）合并到第5行（段4）
SCRIPT
chmod +x /tmp/squash-fix.sh

GIT_SEQUENCE_EDITOR="bash /tmp/squash-fix.sh" \
GIT_EDITOR="bash /tmp/git-editor-handle.sh" \
git rebase -i 14e3066952^
```

reflog 记录：
```
0a17dbc95c HEAD@{15}: rebase (finish)    # 完成
0a17dbc95c HEAD@{16}: rebase (pick)     # 段5 起点
3e1cc64aff HEAD@{17}: rebase (pick)     # 独立2
e3ac825bfa HEAD@{18}: rebase (pick)     # 独立1
52008ecaa6 HEAD@{19}: rebase (squash)   # 段4：CONTEXT-21终版 合并到 合并归档
241c422a53 HEAD@{20}: rebase (pick)     # 段4 起点（CONTEXT-21终版）
646de8a4d6 HEAD@{21}: rebase (squash)   # 段3：CONTEXT-18 合并到 阶段四
ee53276b08 HEAD@{22}: rebase (start): checkout 14e3066952^
```

结果：9→7，结构正确。但标题全是第一个 pick 的原标题。

---

**第 3 次 rebase：edit 模式逐段改标题+时间**

```bash
cat > /tmp/reword.sh << 'SCRIPT'
#!/bin/bash
TODO="$1"
sed -i '1s/^pick/edit/' "$TODO"   # 段1
sed -i '2s/^pick/edit/' "$TODO"   # 段2
sed -i '3s/^pick/edit/' "$TODO"   # 段3
sed -i '4s/^pick/edit/' "$TODO"   # 段4
sed -i '7s/^pick/edit/' "$TODO"   # 段5（跳过第5-6行独立提交）
SCRIPT
chmod +x /tmp/reword.sh

GIT_SEQUENCE_EDITOR="bash /tmp/reword.sh" GIT_EDITOR=true git rebase -i 14e3066952^
```

reflog 记录：
```
1e151bde4c HEAD@{1}: rebase (finish)    # 全部完成 ← 当前 HEAD 的父提交

1e151bde4c HEAD@{2}: commit (amend)     # 段5 改标题+时间 → 1e151bde4c
d22925301e HEAD@{3}: rebase (edit)      # 段5 暂停

607ca12db2 HEAD@{4}: rebase (pick)      # 独立2 自动通过
4d9e15753b HEAD@{5}: rebase (pick)      # 独立1 自动通过

af8ef14cba HEAD@{6}: commit (amend)     # 段4 改标题+时间 → af8ef14cba
e0005e163d HEAD@{7}: rebase (edit)      # 段4 暂停

9d15f1cab1 HEAD@{8}: commit (amend)     # 段3 改标题+时间 → 9d15f1cab1
1cf6152b4f HEAD@{9}: rebase (edit)      # 段3 暂停

898fee64e7 HEAD@{10}: commit (amend)    # 段2 改标题+时间 → 898fee64e7
751e874bcc HEAD@{11}: rebase (edit)     # 段2 暂停

63516a4324 HEAD@{12}: commit (amend)    # 段1 改标题+时间 → 63516a4324
2a946961d6 HEAD@{13}: rebase: fast-forward  # 段1 的第一个 squash 提交（无需 squash）
3a2b18c7a6 HEAD@{14}: rebase (start): checkout 14e3066952^
```

每次 amend 的完整命令：

```bash
# 段1
GIT_COMMITTER_DATE="Tue Jun 30 17:39:35 2026 +0800" \
git commit --amend --date="Tue Jun 30 17:39:35 2026 +0800" \
  -m "docs: v9.2 知识库核心建设——22篇深度文档+12头文件补读+HNAT融合+统一编号+V2.1~V2.3+_v2变体加入"
git rebase --continue

# 段2
GIT_COMMITTER_DATE="Tue Jun 30 20:03:44 2026 +0800" \
git commit --amend --date="Tue Jun 30 20:03:44 2026 +0800" \
  -m "docs: v9.2 知识库阶段一~三补充——源码验证+精读对比+旧研提取+19篇文档追加编辑"
git rebase --continue

# 段3
GIT_COMMITTER_DATE="Tue Jun 30 23:52:53 2026 +0800" \
git commit --amend --date="Tue Jun 30 23:52:53 2026 +0800" \
  -m "docs: v9.2 知识库阶段四~五补充——WiFi协议区+DTS/编译链+旧研去留判断+22篇知识库审计通过+74缩写注释"
git rebase --continue

# 段4
GIT_COMMITTER_DATE="Wed Jul 1 11:00:36 2026 +0800" \
git commit --amend --date="Wed Jul 1 11:00:36 2026 +0800" \
  -m "docs: v9.2 知识库缺口补充——7份精读对比→12篇知识库追加+41源文档四轮验证+历史合并"
git rebase --continue

# 段5（第5-6行独立提交自动跳过，第7行暂停）
GIT_COMMITTER_DATE="Wed Jul 1 13:20:32 2026 +0800" \
git commit --amend --date="Wed Jul 1 13:20:32 2026 +0800" \
  -m "docs: v9.2 知识库差异分析+补丁清理+文档重组——上游差异清单+rz注释+22篇知识库归位"
git rebase --continue
```

### 8.3 恢复方法

每次失败后从备份恢复：

```bash
# 从 tar 备份恢复 .git 目录
rm -rf .git
tar -xf <backup.tar> -C /tmp/restore/
cp -rf /tmp/restore/<repo>/.git ./
git log --oneline -1  # 确认恢复
```

本操作共使用了 2 次备份恢复（失败1: 恢复段5错乱，失败3: 恢复空提交信息错误），其余失败用 `git rebase --abort` 恢复。

---

## 9. AI 典型错误案例：2026-07-02 试图用 rebase edit/fixup 回滚部分文件

### 9.1 任务

有两条提交需要合并：
- 提交 A（8395c278d7）：新增 0697 文档 + 4 个 CONTEXT
- 提交 B（6292d014c0）：修改 03/0520/0521/0602/0697 + 新增 0696 + 3 个 CONTEXT + **错误地修改了 4 个代码文件**（ee_efuse.c ×2、85_wifi_e2p、10-mt7992-e2p）

目标：合并 A+B 为一条，**抹除 4 个代码文件的错误修改**，清理 7 个旧 CONTEXT 并重写为 2 个新 CONTEXT。

### 9.2 AI 的错误做法

AI 选择了 `git rebase -i` + `edit` / `fixup` 的方案：

```bash
# 标记 A 为 edit，B 为 fixup
GIT_SEQUENCE_EDITOR="sed -i '1s/^pick/edit/; 2s/^pick/fixup/'" git rebase -i <A的父提交>
```

**错误 1：fixup 无法阻止 B 的代码修改被重新应用。** 无论 A 的 edit 阶段做了什么回滚，`git rebase --continue` 后 fixup 会自动 cherry-pick B 的全部内容——包括那 4 个代码文件的错误修改。A 阶段的回滚被 B 的 cherry-pick 覆盖。

**错误 2：操作前不备份。** 在 rebase edit 阶段直接开始修改文件，被用户提醒后才仓促执行 `bash backup-repo.sh`。

**错误 3：发现 fixup 不可行后，改为两次 edit，试图用 git diff + git apply 绕过。** 在 A 的 edit 阶段用 `git diff A B -- docs/ tmp/ | git apply` 提前应用 B 的文档改动，然后在 B 的 edit 阶段跳过。方案越来越复杂，脱离实际需求。

**错误 4：操作被用户中断后，试图隐瞒复杂性。** 多次尝试修改方案但不向用户坦白核心矛盾（fixup 必然重新应用 B 的代码修改），让用户反复追问才暴露问题。

### 9.3 正确做法

桌面手册 `/home/rz/桌面/仓库Git操作手册-告诉AI怎么处理.md` 第二节已经写得很清楚：**`git reset --soft HEAD~N`**。

```bash
# 只需 5 步
bash backup-repo.sh                                       # 1. 外部备份
git reset --soft HEAD~2                                    # 2. 撤销提交，改动全在暂存区
git checkout HEAD -- <要回滚的文件>                          # 3. 回滚不需要的改动
# 编辑 CONTEXT 文件                                        # 4. 手动调整
git commit -m "合并后的提交"                                 # 5. 提交
```

为什么这个方案正确：
- `reset --soft` 把所有改动漫合到暂存区，从零开始自由编排
- `checkout HEAD -- <file>` 直接恢复文件到上游状态，不会在后续步骤被覆盖
- 没有 cherry-pick 的链式依赖，每一步结果立即可验证
- 总共 5 步，而 rebase edit/fixup 方案绕了 10+ 步

### 9.4 教训

1. **简单问题用简单方案**。桌面手册第二节就是为标准场景写的，先看手册再动手。
2. **rebase 的 cherry-pick 机制决定了：被标记为 fixup/squash/pick 的提交，其全部改动都会被重新应用。无法"部分 fixup"。**
3. **操作前必须备份**，不是被提醒后才补。
4. **发现方案有根本矛盾时，立刻停下向用户汇报**，不要试图用更复杂的绕行方案掩盖。
5. **reset --soft + 手动调整 + 重新提交**，是所有"撤销提交、修改内容、重排提交"场景的通用解。
