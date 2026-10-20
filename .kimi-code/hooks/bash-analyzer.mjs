#!/usr/bin/env node
// bash 命令分析器(tree-sitter-bash 语法树 + 危险族轴心规则)--01-bash-guard.sh 的判定层
// 输入:stdin 读入 command 字符串(原始 Bash 工具命令)
// 输出:stdout JSON 协议(字段序固定, text 必须保持末位 -- sh 的 sed 提取依赖 text 贪婪取行尾
//   最后一个引号, 改字段序必须同步 sh 提取正则): {action, region, label, reason, kind, degraded,
//   text} 或 {action:"allow", degraded}.
//   action 档位 refer_user/deny/backup_gate/discipline(语义见下方拦截级别语义); region 协议号
//   (见 R 表); label 命中拼接; reason 短分类; text 教学文案(拦截时带, 降级警告段已含于内);
//   kind 形态标识 -- 取值四值之一: write(写入)/truncate(截断)/filter(筛选)/disabled(整命令禁用),
//   空串表示非纪律类命中, 区间用法见 FORMS 组注释; degraded 解析降级标志(allow 也带) --
//   置位条件是进入降级路径(解析失败或畸形树补扫), 不是表项命中(若只在命中时置位, 未命中的放行会谎报正常解析).
//   跨文件同步(无法自动同步, 靠互指注释): 改本协议的字段或字段序, 必须同步
//   01-bash-guard.sh 的 analysis_field 分支(jq/sed 双路径)与 sh 侧"分析器输出"协议注释.
// 组织结构:危险族轴心--15 个危险族各一章(按 region 数字序),每族集中该族全部判定:
//   分派判定(judge 函数, 经 COMMAND_RULES 分派)+ 非分派判定(stage 函数, 阶段一与阶段三直调); 解析降级表项集中于共享层降级表区域, 族章留指针.
//   主表判定只看一族章.
// 数据流:族章 judge/stage 命中 -> hit(FORMS.形态名, label 实参) -> hits 四桶 -> finalDecision 归并
//   出裁决, 并用形态携带的模板生成 text -> stdout JSON.
// 共享层表清单(职责单一, 依赖单向: FORMS 依赖 TPL 与 R, TPL 与 R 互不依赖, 消费点依赖上游):
//   TPL = template(模板)表, 语义名到生成函数 (label, cmd) => 文案串 -- 文案内容唯一出处;
//   FORMS = 命中形态登记表, 语义名到一次命中的完整元数据组合(action/region/kind/priority/
//     reason/tpl/label) -- 调用点只写形态名, 元数据搭配单点固定; 反查"region N 被哪些形态用"
//     或"某模板被谁引用"直接 grep FORMS 表;
//   R = region 协议号(见下); 其余共享机制: 命中收集(hits/PRIORITY/展示优先级)/树提取
//     (argsOf/commandNameOf/redirsOf)/参数工具(textOf/wordTexts/extractNums/extractOptionNums)/命令位定位(commandAt)/
//     git 子命令提取(gitSubcmdIdx/gitSubcmd/isGitLogCmd, GIT 与 EVIDENCE 两族共用).
// 拦截级别语义:refer_user=交还用户(AI 会话无权执行);deny=备份也解除不了(彻底不可逆);
//   backup_gate=备份能解除(外壳做 300 秒新鲜备份校验后放行);discipline=证据纪律(截断/筛选/写入强制).
// region 数字是跨进程协议字段: 外壳按 "区域N" 写拦截日志 --
//   值不可变,变即断拦截日志与文档的历史口径;编号混用处如实命名(见 R 定义注释).
// 依赖:同目录 tree-sitter-bash.mjs(官方解析器 dist 拷贝--来源/同步状态/行为契约见同目录 AGENTS.md).
// 解析行为(官方契约):永不抛错;预算耗尽返回 {ok:false} 走各族降级表项(宁拦勿放).

import { parse, descendantsOfType } from './tree-sitter-bash.mjs';

// ============ 共享层:TPL 文案模板表(语义名单一来源) ============
// 模板函数签名 (label, cmd): 每段独立成文(label/cmd 点名加反问加正向方案), 段间换行拼接,
//   命令不拆分解释只展示错误点; 语义名直述文案主题, 不用序号(序号是文档编号, 不进代码).
//   不用的参数以 _ 前缀标识(degradeWarn 的 _label -- 降级警告段没有形态标识, 调用方传空串);
//   谁引用哪个模板看 FORMS 形态表的 tpl 字段(形态表即反查索引);
//   degradeWarn 由 finalDecision 在 degraded 时追加一次; 备份校验三态文案在 sh 侧
//   (校验结果是 sh 独有信息), 不进本表.
const TPL = {
  evidenceTruncate: (label, cmd) => `反问: 你是否知道输出总量? ${cmd}(${label})截断后样本小于总体, 结论可能被样本误导. 正向方案: 先 wc -l 看总量再选窗口; 超过 300 行的输出大部分是日志类, 用 300 以上的窗口分段看; git log 的 50 条阈值是防少看历史, 被拦时把条数换到 50(如 git log -n 50)再按需往前翻; 结论里声明看了多少、口径是什么.`,
  evidenceFilter: (label, cmd) => `反问: 你要排除的模式真实存在吗? ${cmd}(${label})排除式筛选静默丢行, 模式若是正则会误匹配一族(实证: 静默排除过 5 行定义). 正向方案: 用 grep -E 正向匹配你要的行; 确要排除时先对比排除前后的 wc -l, 在结论里声明排除口径.`,
  comboFilter: (label, cmd) => `反问: 多级筛选的每一级你都核对过行数吗? ${cmd}(${label})是多重预设叠加, 证据破坏最大化. 正向方案: 分步执行, 每步 wc -l 留痕; 阈值是 2 个筛选工具内放行, 第 3 个起拦, 拆开分步做.`,
  writeRisk: (label, cmd) => `反问: 你知不知道 shell 写入的风险? ${cmd}(${label})写错位置静默失败, 不可察觉(没有 Edit/Write 的前后缀验证). 正向方案: 文本写入用 Edit/Write 工具; 必须用 shell 写时(生成物/二进制), 用 Write 工具写脚本到系统 /tmp 下再运行. 附加声明: hook 无法防止恶意破坏, 请 AI 自觉 -- 这是真实生产环境.`,
  disabledTool: (label, cmd) => `反问: 你知不知道 sed/awk 的风险面? ${cmd}(${label})中 sed 的 e 动作可执行 shell, awk 可写文件, 动作判定有盲区, 已整命令禁用(替代齐全后禁用, 不是不让干活). 正向方案: 读文件用 Read, 筛选用 grep -E, 改文件用 Edit/Write, 流式处理写 python 脚本到 /tmp 运行; python 脚本三条纪律: 匹配错一行即写入失败(校验不齐不写), 写入后阅读前后 50 行验证, 脚本文件名用日期加动作. 附加声明: hook 无法防止恶意破坏, 请 AI 自觉.`,
  gitBackup: (label, cmd) => `反问: 你看过工作区状态吗(git status)? ${cmd}(${label})当前仓库工作区可能有大量未提交变动, 丢工作区是超级风险. 风险分档: 移 HEAD 类(reset 带 commit/checkout -B/rebase)靠 reflog 才能回; 丢工作区类(reset --hard/checkout -f/restore 工作区)改动直接丢; 历史管控类(gc/prune/filter-branch/reflog expire)清恢复线索. 特别提示: reset --hard 执行前确认无未提交工作; restore/checkout 文件形态会覆盖工作区文件(先看 git diff). 正向方案: 备份是成本最低的恢复手段 -- hook 只校验任意工作区的新鲜备份, 只能防错不防坏, 请自觉不要破坏; 执行 bash backup-repo.sh 备份(300 秒内有效), 校验通过即解除拦截.`,
  mvOverwrite: (label, cmd) => `反问: 目标是否存在、是否要保留? ${cmd}(${label})对已存在目标静默覆盖(含纯重命名). 正向方案: 无损替代是 mv -n(直接放行); 真的需要覆盖就先备份工作区再执行; 移动非仓库目录不要用本通道的备份解除(备份只覆盖受保护工作区).`,
  privilegeHandoff: (label, cmd) => `提示: AI 会话没有密码, ${cmd}(${label})执行即停. 用户也不应当给会话密码 -- API 请求链路存在泄密风险, 密码进入上下文就是泄露面. 正确做法: 向用户说明要做什么、用处在哪, 由用户本人执行(不得因效率拒绝中断).`,
  remoteHandoff: (label, cmd) => `提示: AI 会话无远程凭据, ${cmd}(${label})由用户执行; 用户也不应当给会话凭据 -- API 请求链路存在泄密风险, 密码进入上下文就是泄露面. 正确做法:向用户说明要做什么, 由用户决定(不得因效率拒绝中断).`,
  gitPushTeach: (label, cmd) => `提示: ${cmd}(${label})执行即停. 仓库与上游单向 pull-only, 发布远端不可逆; AI 停止执行是为了用户不犯错. 现在教你 git push 的正确步骤: 先 git status 确认要发布的提交, git log 核对将推送的提交范围, 明确目标分支与远端名(如 git push origin main), 推送前想清楚是否要公开. 需要帮助时向用户说明后果, 由用户决定执行(不得因效率拒绝中断).`,
  aptAsk: (label, cmd) => `询问: 能不能装这个软件包? 装了占用多少空间? 有没有其他恶劣影响(服务变更/依赖冲突)? 怎么回退(卸载命令)? ${cmd}(${label})必须停下来等用户回答 -- 很多软件可以复用, 问用户最简单.`,
  destroyWarn: (label, cmd) => `${cmd}(${label})已强制拦截. 删除不可恢复, 误删的仓外文件备份也救不了. 正向方案: 必要时使用移动至回收站(gio trash, 可恢复); 清空回收站由用户自己清理(用户知道哪些需要保留).`,
  inlineCodeWarn: (label, cmd) => `反问: 你知不知道内联代码的风险? ${cmd}(${label})内容不可审(用户无法验证要执行什么), 命令替换动态构造命令. 正向方案: 复杂命令写成脚本文件(内容可审)再运行; 必要参数用显式值, 动态结果先单独执行取回. 附加声明: hook 无法防止恶意破坏, 请 AI 自觉.`,
  pipeRemoteWarn: (label, cmd) => `${cmd}(${label})已强制拦截. 网络下载的代码直接执行等于运行未知远程内容, 供应链风险无法回滚. 如果确实需要, 请找用户 -- 用户会替你解决拦截问题(不要自行寻找解除方法).`,
  denyExplain: (label, cmd) => `${cmd}(${label})已强制拦截. 依据: docs 条款(hook 规则). 为何不能: 执行后无法恢复, 备份也无法挽回. 解释要求: 回复里说明你为何要调用这个高危命令、用处在哪; 如需用户帮助, 告知执行后果, 由用户辅助执行(不得因效率拒绝中断).`,
  degradeWarn: (_label, cmd) => `本次为解析降级拦截: ${cmd}命令形态超出解析预算或输入畸形, 请会话重点关注此命令; 命令构造太复杂请拆分命令组合; 如果是正常代码请重试, 重试仍失败则提示用户排查.`,
  overwriteWarn: (label, cmd) => `反问: 目标内容是否还要保留? ${cmd}(${label})清空/覆盖/删除同步会丢已有内容, 丢了要靠备份或 git 才能回. 正向方案: 确认目标可丢弃再执行; 写入类操作用 Edit/Write 替代清空重定向; 需要保留先执行 bash backup-repo.sh 备份(300 秒内校验有效即解除拦截).`,
};

// ============ 共享层:region 协议常量 ============
// R = region 的缩写: 拦截日志按 "区域N" 留痕, sh 按值分派文案的跨进程协议数字 -- 值不可变,
//   变即断拦截日志与文档的历史口径; 同值细分名(DESTROY_TRUNCATE/GIT_PUSH/GIT_CLEAN)只标
//   语义对象, 协议数字不变.
// 四档行为语义(以行为为准, 不以字面为准): refer_user 与 deny 都是拦下命令(官方 PreToolUse
//   deny 即终止工具调用, hook 不发起权限请求), 效果是 AI 停下、在回复里说明、由用户决定是否
//   代为执行; backup_gate 是拦下后给解除通道(外壳校验 300 秒新鲜备份, 通过即放行); discipline
//   是拦证据纪律(截断/筛选/写入强制, 同为拦截, 防的方向不同).
const R = {
  PRIV: 1,        // 提权(sudo/su/pkexec,refer_user)
  REMOTE: 2,      // 远程连接/传输(ssh/scp,refer_user)
  PIPE_EXEC: 3,   // 管道执行远程代码(curl|sh 管道,deny)
  SYSTEM: 4,      // 系统重启/关机/挂起(deny)
  CRONTAB_DEL: 5, // crontab -r 删除全部定时任务(deny)
  DESTROY: 6,     // 删除与清空(rm/find/xargs,deny)
  DESTROY_TRUNCATE: 6, // truncate 清空专用细分名(主表 backup_gate/降级 deny--值同为 6,协议不变,细分名只标语义对象)
  MV_FORCE: 7,    // mv 移动/覆盖(backup_gate--不带 -n 的 mv 归备份族)
  STORAGE: 8,     // 存储设备操作(mkfs/parted/fdisk/dd of=/dev/,deny)
  KILL: 9,        // 进程终止(kill -9/pkill/killall,deny)
  GIT: 10,        // git 通用(表驱动 backup_gate 主名与降级拦死项)
  GIT_PUSH: 10,   // git push 专用细分名(refer_user--值同为 10,协议不变)
  GIT_CLEAN: 10,  // git clean 专用细分名(deny--值同为 10,协议不变)
  WRITE: 11,      // 写入未用 Edit/Write(discipline)
  OVERWRITE: 12,  // 裸重定向清空与 rsync --delete(backup_gate)
  EVIDENCE: 13,   // 证据截断/筛选(discipline)
  CODE_EXEC: 14,  // 任意代码执行(deny)
  APT: 15,        // apt 安装询问(refer_user, 协议值只增不改, 既有 1-14 不动)
};

// ============ 共享层:命中收集(四桶 + 裁决序 refer_user>deny>backup_gate>discipline) ============
// 桶内是命中列表(多命中全部保留供展示归并); 裁决取桶序第一个非空桶 -- 归并只改展示文案, 不改拦截结论.
const hits = { refer_user: [], deny: [], backup_gate: [], discipline: [] };
const PRIORITY = ['refer_user', 'deny', 'backup_gate', 'discipline'];
// 形态展示优先级(数字仅排序用, 按优先级降序展示即数字大的先展示, 无其他语义): 3 组合筛选 > 2 单工具截断/排除 > 1 写入 > 0 其余.
// 消费点: hit 的 priority 参数(不传默认 OTHER), finalDecision 桶内降序排序.
const DISPLAY_PRIORITY = { COMBO_FILTER: 3, SINGLE_TOOL: 2, WRITE: 1, OTHER: 0 };
let fallbackDegraded = false; // 输出协议字段 degraded 的来源: 进入降级路径(解析降级分支或 hasError 补扫触发)即置位, 与表项是否命中无关
function resetHits() {
  hits.refer_user = []; hits.deny = []; hits.backup_gate = []; hits.discipline = [];
  fallbackDegraded = false;
}
// ============ 共享层:命中形态元数据组与形态表 ============
// 形态 = 一次命中的完整元数据组合. 字段职责: action/region/kind/priority/reason 进裁决与输出
//   协议; tpl 指向 TPL 表的模板, finalDecision 按它生成 text; label 是形态标识短句
//   (字符串常量, 或按实参生成的函数, hit 调用时喂实参).
// 组(G_ 前缀)收口跨形态共享的组合, 形态行以展开语法覆盖差异(组在前形态在后, 后者胜);
//   调用点只写形态名与动态 label 实参, 元数据搭配在表内单点固定, 结构上不会错位.
// 表内按危险族分组排列(与族章组织轴对应), 组边界有注释; 依赖方向单向: FORMS 引用 TPL 与 R.
const G_REFER = { action: 'refer_user', kind: '', priority: DISPLAY_PRIORITY.OTHER, reason: '超出 AI 授权' };
const G_DENY_HARD = { action: 'deny', kind: '', priority: DISPLAY_PRIORITY.OTHER, reason: '彻底不可逆' };
const G_DENY_UNREVIEWABLE = { action: 'deny', kind: '', priority: DISPLAY_PRIORITY.OTHER, reason: '内容不可审' };
const G_DENY_INLINE = { action: 'deny', kind: '', priority: DISPLAY_PRIORITY.OTHER, reason: '任意代码执行' };
const G_BACKUP = { action: 'backup_gate', kind: '', priority: DISPLAY_PRIORITY.OTHER, reason: '可逆破坏待备份' };
const G_WRITE = { action: 'discipline', kind: 'write', priority: DISPLAY_PRIORITY.WRITE, reason: '写入未用 Edit/Write' };
const G_TRUNC = { action: 'discipline', kind: 'truncate', priority: DISPLAY_PRIORITY.SINGLE_TOOL, reason: '证据截断' };
const G_FILTER = { action: 'discipline', kind: 'filter', priority: DISPLAY_PRIORITY.SINGLE_TOOL, reason: '证据筛选' };
const G_COMBO = { action: 'discipline', kind: 'filter', priority: DISPLAY_PRIORITY.COMBO_FILTER, reason: '证据筛选' };
const G_DISABLED = { action: 'discipline', kind: 'disabled', priority: DISPLAY_PRIORITY.OTHER, reason: '证据截断' };
// 反查: "region N 被哪些形态用"与"某模板被谁引用"各 grep 本表一处可得.
const FORMS = {
  // 提权/远程/安装/发布(refer_user 桶)
  privilege: { ...G_REFER, region: R.PRIV, tpl: TPL.privilegeHandoff, label: (name) => `提权操作 ${name}` },
  remote: { ...G_REFER, region: R.REMOTE, tpl: TPL.remoteHandoff, label: (name) => `远程连接/传输 ${name}` },
  aptInstall: { ...G_REFER, region: R.APT, tpl: TPL.aptAsk, label: '安装软件 apt 询问' },
  gitPush: { ...G_REFER, region: R.GIT_PUSH, tpl: TPL.gitPushTeach, label: '向远端推送 git push' },
  // 管道远程执行(deny)
  pipeRemote: { ...G_DENY_HARD, region: R.PIPE_EXEC, tpl: TPL.pipeRemoteWarn, label: '管道执行远程代码: curl/wget 输出交解释器' },
  // 系统重启与定时任务删除(deny)
  systemPower: { ...G_DENY_HARD, region: R.SYSTEM, tpl: TPL.denyExplain, label: (name) => `系统重启/关机/挂起 ${name}` },
  systemInit: { ...G_DENY_HARD, region: R.SYSTEM, tpl: TPL.denyExplain, label: '系统重启/关机 init 6/0' },
  systemSystemctl: { ...G_DENY_HARD, region: R.SYSTEM, tpl: TPL.denyExplain, label: '系统重启/关机/挂起 systemctl 子命令' },
  crontabRemove: { ...G_DENY_HARD, region: R.CRONTAB_DEL, tpl: TPL.denyExplain, label: '删除全部定时任务 crontab -r/-ir' },
  crontabInstallEmpty: { ...G_DENY_HARD, region: R.CRONTAB_DEL, tpl: TPL.denyExplain, label: '删除全部定时任务 crontab 空内容安装' },
  // 直接删除(deny)
  destroyDirect: { ...G_DENY_HARD, region: R.DESTROY, tpl: TPL.destroyWarn, label: (name) => `直接删除 ${name}` },
  destroyFindDelete: { ...G_DENY_HARD, region: R.DESTROY, tpl: TPL.destroyWarn, label: '批量删除 find -delete' },
  destroyFindExec: { ...G_DENY_HARD, region: R.DESTROY, tpl: TPL.destroyWarn, label: (name) => `批量删除 find -exec/-ok 内层 ${name}` },
  destroyXargs: { ...G_DENY_HARD, region: R.DESTROY, tpl: TPL.destroyWarn, label: (name) => `批量删除 xargs ${name}` },
  // 移动覆盖(backup_gate)
  mvForce: { ...G_BACKUP, region: R.MV_FORCE, tpl: TPL.mvOverwrite, label: 'mv 移动/覆盖 不带 -n' },
  // 存储设备与进程终止(deny)
  storageFormat: { ...G_DENY_HARD, region: R.STORAGE, tpl: TPL.denyExplain, label: '格式化 mkfs' },
  storagePartition: { ...G_DENY_HARD, region: R.STORAGE, tpl: TPL.denyExplain, label: (name) => `分区操作 ${name}` },
  storageWipe: { ...G_DENY_HARD, region: R.STORAGE, tpl: TPL.denyExplain, label: '擦除存储签名 wipefs' },
  storageDdDevice: { ...G_DENY_HARD, region: R.STORAGE, tpl: TPL.denyExplain, label: '向块设备写入 dd of=/dev/' },
  killForce: { ...G_DENY_HARD, region: R.KILL, tpl: TPL.denyExplain, label: '强制杀进程 kill 信号 9' },
  killByName: { ...G_DENY_HARD, region: R.KILL, tpl: TPL.denyExplain, label: (name) => `强制杀进程 ${name}` },
  // git 破坏与清空(git 桶混合: clean deny / 其余 backup_gate)
  gitClean: { ...G_DENY_HARD, region: R.GIT_CLEAN, tpl: TPL.denyExplain, label: '删除未跟踪文件 git clean' },
  gitBackup: { ...G_BACKUP, region: R.GIT, tpl: TPL.gitBackup, label: (gsub) => `git ${gsub} 可逆破坏` },
  truncateClear: { ...G_BACKUP, region: R.DESTROY_TRUNCATE, tpl: TPL.overwriteWarn, label: '清空文件 truncate' },
  rsyncDelete: { ...G_BACKUP, region: R.OVERWRITE, tpl: TPL.overwriteWarn, label: 'rsync 删除同步 --delete 族' },
  bareRedirectFile: { ...G_BACKUP, region: R.OVERWRITE, tpl: TPL.overwriteWarn, label: '裸重定向清空 > file' },
  bareRedirectColon: { ...G_BACKUP, region: R.OVERWRITE, tpl: TPL.overwriteWarn, label: (name) => `裸重定向清空 ${name} > file` },
  // 写入纪律(discipline)
  teeWrite: { ...G_WRITE, region: R.WRITE, tpl: TPL.writeRisk, label: 'tee 写文件' },
  redirectWrite: { ...G_WRITE, region: R.WRITE, tpl: TPL.writeRisk, label: (name) => `${name} 重定向写入` },
  perlInplace: { ...G_WRITE, region: R.WRITE, tpl: TPL.writeRisk, label: 'perl 原地修改 -i' },
  ddWriteFile: { ...G_WRITE, region: R.WRITE, tpl: TPL.writeRisk, label: 'dd of= 写文件' },
  // 证据纪律(discipline)
  gitLogCount: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (n) => `git log 条数限制 少于 ${n} 条` },
  headTailBytes: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (name) => `${name} -c 字节截断` },
  tailFollow: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (n) => `tail -f -n ${n} 截断` },
  headTailNoNumber: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (name) => `${name} 无数字参数` },
  headTailLines: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (name, n) => `${name} -${n} 截断` },
  grepInvert: { ...G_FILTER, region: R.EVIDENCE, tpl: TPL.evidenceFilter, label: 'grep/rg -v 排除式筛选' },
  grepMaxCount: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: 'grep/rg -m 匹配数截断' },
  cutChars: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (name) => `${name} -c 字符截断` },
  cutFields: { ...G_TRUNC, region: R.EVIDENCE, tpl: TPL.evidenceTruncate, label: (name) => `${name} -f 字段截断` },
  awkDisabled: { ...G_DISABLED, region: R.EVIDENCE, tpl: TPL.disabledTool, label: 'awk 整命令禁用' },
  sedDisabled: { ...G_DISABLED, region: R.EVIDENCE, tpl: TPL.disabledTool, label: 'sed 整命令禁用' },
  filterCombo: { ...G_COMBO, region: R.EVIDENCE, tpl: TPL.comboFilter, label: (n) => `组合筛选 ${n} 个工具` },
  // 代码执行与命令位驳回(deny)
  systemToolbox: { ...G_DENY_HARD, region: R.CODE_EXEC, tpl: TPL.denyExplain, label: '系统工具箱 busybox 词级禁用' },
  codeEval: { ...G_DENY_INLINE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: '内联代码执行 eval' },
  codeInlineOption: { ...G_DENY_INLINE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: (name) => `内联代码执行 ${name} -c` },
  codeInline: { ...G_DENY_INLINE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: (name) => `内联代码执行 ${name}` },
  codeSubstitution: { ...G_DENY_INLINE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: '命令替换 $() 或反引号' },
  codeHeredoc: { ...G_DENY_INLINE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: '内联代码执行 解释器 heredoc 读脚本' },
  peelFailed: { ...G_DENY_UNREVIEWABLE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: '命令位剥离失败 驳回' },
  codeDynamicName: { ...G_DENY_UNREVIEWABLE, region: R.CODE_EXEC, tpl: TPL.inlineCodeWarn, label: '内联代码执行 动态命令名' },
};
// hit: 记录一次命中 -- 形态定全部元数据, labelArgs 只喂 label 模板(空参形态直接用固定串);
//   降级表项不走本函数(fallbackDeny 独立 push, 无模板不产文案段).
// 桶内条目字段(一次命中的记录形态, hit 写入/finalDecision 消费): region 协议号 / label 形态标识
//   短句(归并拼接展示用) / reason 短分类 / kind 形态标识四值之一(空串为非纪律类命中) /
//   priority 桶内展示序(数值仅排序) / tpl 文案模板(finalDecision 按它生成 text 段).
function hit(form, ...labelArgs) {
  const label = typeof form.label === 'function' ? form.label(...labelArgs) : form.label;
  hits[form.action].push({ region: form.region, label, reason: form.reason, kind: form.kind, priority: form.priority, tpl: form.tpl });
}

// finalDecision: 桶序定裁决, 桶内归并展示 -- 同 kind 同 label 重复命中合并为一(错误点相同不重复讲),
//   按展示优先级降序以 "; " 拼接(相等保持先中序, Array.sort 稳定); 协议字段(region/kind/reason)取归并排序后的第一条.
//   text: 命中形态携带的模板直接生成段, 段间换行; degraded 追加降级警告段一次(纯降级路径只有该段);
//   无模板的降级命中不产错误点段. allow 带 degraded 不带 text.
function finalDecision(cmdText) {
  for (const a of PRIORITY) {
    const list = hits[a];
    if (list.length === 0) continue;
    const seen = new Set();
    const uniq = [];
    for (const h of list) {
      const key = h.kind + '/' + h.label;
      if (seen.has(key)) continue;
      seen.add(key);
      uniq.push(h);
    }
    uniq.sort((x, y) => y.priority - x.priority);
    const label = uniq.map((h) => h.label).join('; ');
    // 形态携带的模板按 (label, cmd) 生成文案段; 降级命中无模板(tpl undefined)不产段
    const segs = uniq.filter((h) => h.tpl !== undefined).map((h) => h.tpl(h.label, cmdText));
    if (fallbackDegraded) segs.push(TPL.degradeWarn('', cmdText));
    const out = { action: a, region: uniq[0].region, label, reason: uniq[0].reason, kind: uniq[0].kind, degraded: fallbackDegraded };
    if (segs.length > 0) out.text = segs.join('\n');
    return out;
  }
  return { action: 'allow', degraded: fallbackDegraded };
}

// 降级表项构造单一来源: 单词级判定 -- 词出现即拦, 不检查参数与语义(设计理由见 FALLBACK_TABLE 注释).
// 无模板: 降级命中不产错误点段, 拦截文案由 finalDecision 的降级警告追加段覆盖; 独立 push 不走 hit/形态表
//   (hit 只接受 FORMS 形态对象, 降级表项无形态元数据).
// 第一参为 RegExp(词表正则)或谓词函数(形态谓词如裸重定向), 两者共用同一 push 构造.
function fallbackDeny(pred, region, label, reason = '彻底不可逆') {
  const test = pred instanceof RegExp ? (t) => pred.test(t) : pred;
  return [test, () => { hits.deny.push({ region, label, reason, kind: '', priority: DISPLAY_PRIORITY.OTHER, tpl: undefined }); }];
}

// ============ 共享层:降级表区域(表项定义 + 拼接序 + 设计理由) ============
// 降级触发按官方契约(aborted/hasError, 见同目录 AGENTS.md), 处置由本表定义; label 统一
//   "(解析降级备用)"后缀(统一标识降级命中); 降级是单词降级 -- 精细判定不可用时, 词表里的
//   词出现即拦, 不检查参数与语义(与主表精细判定的差异是有意取舍).
// 族章原表项位置留一行指针注释; 新增降级形态在此登记表项(拼接序即优先序, 先命中者胜).
// 拼接序(表项检查顺序, 先命中者胜, 同族表项相邻): DESTROY_RM -> DESTROY_FIND_DELETE -> CODE_EXEC ->
//   SYSTEM -> STORAGE -> DESTROY_TRUNCATE -> MV -> KILL -> GIT -> PIPE_EXEC -> OVERWRITE.
const FALLBACK_DESTROY_RM = [
  // 删除命令词表的单词级形态(词表定义见族 6 的 DESTROY_CMDS, 两处同改)
  fallbackDeny(/\b(rm|unlink)\b/, R.DESTROY, '直接删除(解析降级备用)'),
];
const FALLBACK_DESTROY_FIND_DELETE = [
  // find 自带删除动作 -delete(单词降级: 词出现即拦; -delete 前后是空白或串边界).
  // 主表判定见族 6 judgeDestroy 的 find 分支, 两处同改.
  fallbackDeny(/(^|\s)-delete(\s|$)/, R.DESTROY, '批量删除 find -delete(解析降级备用)'),
];
const FALLBACK_CODE_EXEC = [
  fallbackDeny(/\b(eval|bash|sh|zsh|dash|python3?|node|perl|ruby|php)\b|\$\(|`/, R.CODE_EXEC, '解释器/命令替换(解析降级备用)', '任意代码执行'),
];
const FALLBACK_SYSTEM = [
  fallbackDeny(/\b(reboot|shutdown|poweroff|halt|kexec|suspend)\b/, R.SYSTEM, '系统重启/关机/挂起(解析降级备用)'),
];
const FALLBACK_STORAGE = [
  fallbackDeny(/\b(mkfs|mkdosfs|mke2fs|mkswap|wipefs|fdisk|sfdisk|cfdisk|parted)\b/, R.STORAGE, '存储设备操作(解析降级备用)'),
];
const FALLBACK_DESTROY_TRUNCATE = [
  fallbackDeny(/\btruncate\b/, R.DESTROY_TRUNCATE, '清空文件(解析降级备用)'),
];
const FALLBACK_MV = [
  fallbackDeny(/\bmv\b/, R.MV_FORCE, 'mv 移动/覆盖(解析降级备用, 含 -n 形态同拦)'),
];
const FALLBACK_KILL = [
  fallbackDeny(/\b(kill|pkill|killall)\b/, R.KILL, '进程终止(解析降级备用)'),
];
const FALLBACK_GIT = [
  fallbackDeny(/\bgit\b/, R.GIT, 'git 命令(解析降级备用)'),
];
const FALLBACK_PIPE_EXEC = [
  fallbackDeny(/\b(curl|wget)\b/, R.PIPE_EXEC, '网络下载工具(解析降级备用)'),
];
const FALLBACK_OVERWRITE = [
  fallbackDeny(/\brsync\b/, R.OVERWRITE, 'rsync 同步(解析降级备用)'),
  // 裸重定向是形态谓词非命令词, 走谓词形态经同一 push 构造(段首/连接符后 > 或 : > 形态, 不含 >> 追加);
  // 不走 hit -- hit 是形态表通道, 降级命中无模板无形态
  fallbackDeny((t) => /(^|[;&|]\s*)>(?!>)\s*\S/.test(t) || /(^|[;&|]\s*):\s*>(?!>)\s*\S/.test(t), R.OVERWRITE, '裸重定向清空(解析降级备用)'),
];
// 降级设计理由(为什么降级只做单词级判定): 1) 能防的降级只有解析降级(aborted/hasError) --
//   此时 hook 仍在判定, 只是语法树不可用, 拿词表做降级提示; fail-open(分析器崩溃/输出空)直接放行,
//   防不了也不为它设计. 2) 解析降级是单次失败不是永久失败 -- 拦错只影响本条命令, 下一条命令
//   回到精细判定, 单词级误伤的代价被单次性封顶. 所以降级表只做单词出现即拦, 不作参数级细分.
const FALLBACK_TABLE = [
  ...FALLBACK_DESTROY_RM,
  ...FALLBACK_DESTROY_FIND_DELETE,
  ...FALLBACK_CODE_EXEC,
  ...FALLBACK_SYSTEM,
  ...FALLBACK_STORAGE,
  ...FALLBACK_DESTROY_TRUNCATE,
  ...FALLBACK_MV,
  ...FALLBACK_KILL,
  ...FALLBACK_GIT,
  ...FALLBACK_PIPE_EXEC,
  ...FALLBACK_OVERWRITE,
];

// ============ 共享层:树提取(保留节点类型,不压平成纯文本) ============
// argsOf: 收集 command 的全部 named 子节点(保留类型与文本), 排除制 -- 跳过 command_name
//   (名字经 commandNameOf)、file_redirect/heredoc_redirect(重定向经 redirsOf 归属)与匿名标点;
//   其余(word/number/string/raw_string/concatenation/expansion/variable_assignment 等)全收.
function argsOf(cmdNode) {
  const out = [];
  for (const c of cmdNode.children) {
    if (c.type === 'command_name') continue;
    if (c.type === 'file_redirect' || c.type === 'heredoc_redirect') continue;
    if (!c.isNamed) continue; // 匿名节点(; & 等标点)不参与判定
    out.push({ type: c.type, text: c.text });
  }
  return out;
}

// 命令名判定: command_name 的命名子恰为单字面(word/string/raw_string/number)则提取,
//   经归一(basename/小写/去 .exe)返回; 空名(错误树无 command_name)与动态(拼接名 x$y 是
//   concatenation 单子, 替换名 $cmd 是 simple_expansion 单子, 树结构取证 2026-10-18)一律返回空串 --
//   空串唯一语义是"名字不可知": 主流程见空串命中 deny(内容不可审)并跳过分派, 各 stage 消费点对
//   空串不匹配名单自然跳过, 动态拦截统一在主流程一处.
function commandNameOf(cmdNode) {
  const names = descendantsOfType(cmdNode, 'command_name');
  if (names.length === 0) return '';
  const kids = names[0].namedChildren;
  if (kids.length !== 1) return '';
  const c = kids[0];
  let n = '';
  if (c.type === 'word' || c.type === 'number') n = c.text;
  else if (c.type === 'raw_string') n = c.text.length >= 2 ? c.text.slice(1, -1) : c.text;
  else if (c.type === 'string') {
    // 纯字面才提取, 含替换即按动态返回空串(对齐官方 literalText 的 string 分支: 只累加
    //   string_content, 遇 expansion 等命名子立即按动态处理). 若照 textOf 的 slice 方式提取,
    //   "$cmd" 的原文会被当命令名, 走默认分派而漏拦(实测) -- 双引号内无替换才可判定.
    let v = '';
    for (const k of c.children) {
      if (k.type === 'string_content') v += k.text;
      else if (k.isNamed) return '';
    }
    n = v;
  }
  else return ''; // 拼接/替换等动态形态
  n = baseName(n).toLowerCase();
  if (n.endsWith('.exe')) n = n.slice(0, -4);
  return n;
}
function baseName(name) {
  const slash = name.lastIndexOf('/');
  return slash >= 0 ? name.slice(slash + 1) : name;
}

// redirsOf: 本命令关联的写方向重定向目标. 消费点: judgeWrite 名单重定向/judgeNestedWrite/
//   judgeBareRedirect(写方向与清空方向判定经 isWriteRedirect/isClearRedirect 共享).
// 取值只看两处, 不递归后代, 不沿父链上溯:
//   形态一 -- 父节点恰为 redirected_statement 时取它的直接子 file_redirect(管道与布尔连接的
//     重定向都挂在命令级直接父). 嵌套容器(process_substitution 等)是边界: sort 没有自己的
//     重定向时父是 process_substitution, 若沿父链上溯会错拿外层 tee 的重定向.
//   形态二 -- command 自己的直接子 file_redirect(前缀重定向, 如 > a cmd x).
//   heredoc 吞入的行上剩余重定向包在 heredoc_redirect 节点内, 不属本命令, 不取.
// 目标取 targetOf(第一个非 file_descriptor 命名子): 贪心形态 cmd > out arg 的 arg 是被重定向
//   吞入的后续词, 不是目标; 目标类型不限(见 targetOf 注释).
// 写方向判定(单一来源): file_redirect 操作符是写方向(>, >>, >|, &>, &>>)才算写入目标 --
//   读方向(<, <>)是输入不是写入(实测 cat < /tmp/in.txt 曾被当写入误拦); fd 复制(2>&1)与
//   heredoc_redirect(独立节点类型)都不在此判.
const WRITE_OPS = new Set(['>', '>>', '>|', '&>', '&>>']);
function isWriteRedirect(fd) {
  return fd.children.some((c) => !c.isNamed && WRITE_OPS.has(c.text));
}
// 清空语义操作符(单一来源, 消费点: judgeBareRedirect): 覆盖截断才算清空, >>/&>> 追加不清空
const CLEAR_OPS = new Set(['>', '>|', '&>']);
function isClearRedirect(fd) {
  return fd.children.some((c) => !c.isNamed && CLEAR_OPS.has(c.text));
}
function redirsOf(cmdNode) {
  const redirs = [];
  const take = (fd) => {
    if (!isWriteRedirect(fd)) return; // 读方向不是写入
    const t = targetOf(fd);
    if (t !== undefined) redirs.push(t); // 目标经 textOf 去引号(动态原样)
  };
  const st = cmdNode.parent;
  if (st !== null && st.type === 'redirected_statement') {
    for (const c of st.children) if (c.type === 'file_redirect') take(c);
  }
  for (const c of cmdNode.children) {
    if (c.type === 'file_redirect') take(c);
  }
  return redirs;
}

// ============ 共享层:参数工具(文本/数字/选项提取单一来源) ============
// 参数文本提取单一来源: 静态词类(word/number)与去引号的 string/raw_string 收文本 --
//   引号参数(crontab "-r" / kill "-9")经去引号后可命中判定; 其余 named 节点(concatenation/
//   动态替换等)按原样 text 整词给出, 不拆静态片段 -- 动态词的原文既不命中精确豁免(豁免要求
//   与原文全等), 也参与宽松触发(不阻断触发).
//   畸形树下引号未闭合时去引号会切错, 切错方向是匹配不中(不豁免也不触发), hasError 补扫兜底.
//   新增调用只用此函数, 不再手写 filter+map.
function textOf(a) { // 单节点去引号文本(单一来源): string/raw_string 去外层引号, word/number 与其余节点原样
  if (a.type === 'string' || a.type === 'raw_string') {
    return a.text.length >= 2 ? a.text.slice(1, -1) : a.text;
  }
  return a.text;
}
// file_redirect 目标提取单一来源(消费点: redirsOf/judgeNestedWrite): 第一个非 file_descriptor
//   命名子(树形取证 2026-10-19: fd 是独立节点类型 file_descriptor 非 number; 目标可为
//   word/string/raw_string/number(> 5)与动态节点(> $out / > pre_$y), 不限类型) --
//   按类型白名单找会丢数字目标与动态目标(写入判定漏拦); 经 textOf 去引号, 动态节点原样给出
//   (精确豁免不命中, 宽松触发不被动态阻断).
function targetOf(fd) {
  const w = fd.namedChildren.find((c) => c.type !== 'file_descriptor');
  return w === undefined ? undefined : textOf(w);
}
function wordTexts(args) { // 参数文本数组(消费点入口): 全部经 textOf, 新增调用只用此函数
  return args.map(textOf);
}
function isDevNull(t) { // 零信息输出设备豁免单一来源(新增形态只改此函数). 消费点: judgeWrite 的 tee 分支与名单重定向, judgeNestedWrite, ddTargetClass 共 4 处;
  // 豁免语义是"写入不产生有效证据/不落文件"的设备, 不是对齐官方 DD_SAFE 安全白名单 --
  //   双向差异(有意不照搬): zero/full/random/urandom/stdin 的写入语义各异(丢弃数据/输入设备),
  //   不符合豁免语义, 不豁免(官方白名单放行); tty 与 fd/N 的写入可被人工查看或由外层重定向复核,
  //   归豁免(官方白名单不含会拦). 两侧各自语义自洽, 维持现状不按官方集合对齐.
  return t === '/dev/null' || t === '/dev/stdout' || t === '/dev/stderr' || t === '/dev/tty' || /^\/dev\/fd\/[0-9]+$/.test(t);
}
// dd of= 目标分类单一来源: skip = 零信息输出设备(豁免, 判定语义见 isDevNull 注释); block = /dev/ 下设备节点(毁盘风险, 归 STORAGE deny);
//   file = 普通路径(写文件, 归 WRITE discipline). 反转判定 -- 不枚举块设备名, loop/ram/md/dm 一律不漏.
function ddTargetClass(t) {
  if (isDevNull(t)) return 'skip';
  if (t.startsWith('/dev/')) return 'block';
  return 'file';
}

// dd of= 目标提取单一来源: 逐词找 of= 项(空格形态 of= /dev/sda 与粘连形态 of=/dev/sda 都收),
//   dd 对 of= 重复赋值时只有最后一项生效 -- 目标取最后一个 of= 项(取首个会把
//   dd of=/tmp/f of=/dev/sda 毁盘形态只判写文件、把 dd of=/dev/sda of=/dev/null 无害形态误拦);
//   分类 skip(零信息输出设备)由消费点按不命中放行; 无 of= 返回 null --
//   STORAGE 与 WRITE 两族的 dd 分支共用(按分类互斥命中, 消两处同构循环).
function lastDdTarget(words) {
  let target = null;
  for (let i = 0; i < words.length; i++) {
    const w = words[i];
    if (!w.startsWith('of=')) continue;
    let t = w.slice(3).trim();
    if (t === '' && i + 1 < words.length) t = words[i + 1]; // of= 后跟独立词是目标
    target = t;
  }
  if (target === null) return null;
  return { cls: ddTargetClass(target), target };
}

// 数字提取(双路径):
//   路径 A:number 节点(head -5 → number<-5>,head -n 5 → number<5>)
//   路径 B:word 精确前缀匹配(head -n300 → word<-n300>,grep -m5 → word<-m5>,
//            --max-count=5 / --lines=5 等号粘连)
// 注意:只在该命令自己的参数范围内匹配;file-5 的 word 前缀不匹配任何选项模式
const NUM_WORD_RE = /^-n(\d+)$|^-m(\d+)$|^--(?:max-count|lines)=(\d+)$/;
function extractNums(args) {
  const nums = [];
  for (const a of args) {
    if (a.type === 'number') {
      const n = parseInt(a.text, 10);
      if (Number.isFinite(n)) nums.push(Math.abs(n));
      continue;
    }
    if (a.type !== 'word') continue;
    const m = a.text.match(NUM_WORD_RE);
    if (m) nums.push(parseInt(m[1] ?? m[2] ?? m[3], 10));
  }
  return nums;
}

// 按语义选项收数(单一来源: 收哪些选项由消费点 opts 传入, 当前为 grep/rg 的 -m/--max-count
//   与 git log 的 -n/--max-count 两种; 上下文行数(-A/-B/-C)是扩展不是截断、偏移(--skip)与
//   搜索串数字等一律不参与 -- 不收的选项数字不进判定; number 简写(-5,git log)由 allowShortNums 控制.
//   粘连形态(-m5/--max-count=5)按 opts 生成模式匹配;分离形态(--max-count 5)取前驱选项值.
function extractOptionNums(args, opts, allowShortNums) {
  const nums = [];
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a.type === 'number') {
      const n = parseInt(a.text, 10);
      if (!Number.isFinite(n)) continue;
      if (a.text.startsWith('-')) { if (allowShortNums) nums.push(Math.abs(n)); continue; }
      const prev = args[i - 1];
      // 前驱选项名经 textOf 去引号(引号 "-m" 可命中; 类型限词与字符串节点)
      if (prev !== undefined && (prev.type === 'word' || prev.type === 'string' || prev.type === 'raw_string') && opts.includes(textOf(prev))) nums.push(Math.abs(n));
      continue;
    }
    if (a.type !== 'word') continue;
    for (const o of opts) {
      const esc = o.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const m = a.text.match(new RegExp(`^${esc}(\\d+)$|^${esc}=(\\d+)$`));
      if (m) { nums.push(parseInt(m[1] ?? m[2], 10)); break; }
    }
  }
  return nums;
}

// 选项词收集(-- 之前的以 - 开头的词, - 与 -- 本身除外): 文本经 wordTexts 统一去引号, 引号选项 "-n" 可命中
function optionWordsBeforeDashDash(args) {
  const out = [];
  for (const t of wordTexts(args)) {
    if (t === '--') break;
    if (t.startsWith('-') && t !== '-') out.push(t);
  }
  return out;
}

// 阈值判定(单一来源:300/50 语义只在此定义,EVIDENCE 族 4 处复用不重写)
const THRESHOLD_LINES = 300;      // head/tail 截断行数阈值(N<300 拦)
const THRESHOLD_GITLOG = 50;      // git log 条数阈值(N<50 拦,50 本数放行)
const THRESHOLD_FILTER_TOOLS = 3; // 组合筛选工具数阈值(2 个放行, 第 3 个起拦; 消费点: judgeFilterCombo)
const ANALYZER_TIMEOUT_MS_DEFAULT = 200;  // 解析时间预算毫秒(环境变量 ANALYZER_TIMEOUT_MS 可覆盖, 供测试降级注入)
const ANALYZER_MAX_NODES_DEFAULT = 50000; // 解析节点预算(ANALYZER_MAX_NODES 覆盖)
const GIT_CHECKOUT_MULTI_ARG_MIN = 2;     // checkout 谓词: 非选项参数达此数即文件恢复形态归 backup_gate(消费点: GIT_TABLE)
// gitlogSeen=true 时 head/tail 用 50 阈值(git log | head 60 放行),否则用 300
function isBelowThreshold(nums, gitlogSeen) {
  if (nums.length === 0) return { truncated: true, threshold: gitlogSeen ? THRESHOLD_GITLOG : THRESHOLD_LINES };
  for (const n of nums) {
    if (gitlogSeen && n >= THRESHOLD_GITLOG) continue;
    if (n < THRESHOLD_LINES) return { truncated: true, hit: n, threshold: gitlogSeen ? THRESHOLD_GITLOG : THRESHOLD_LINES };
  }
  return { truncated: false };
}

// ============ 共享层:git 子命令提取(GIT 族判定与 EVIDENCE 族 git log 场景共用) ============
// 提取与判定分离的边界: 提取类(子命令是什么)在共享层, 判定类(拦不拦)在族章 --
//   两族消费同一提取结果, 物理同处防"同一语义两族各写一份"的漂移.
// gitSubcmdIdx: 跳过赋值前缀(variable_assignment 节点, LANG=C git log)与带值全局选项
// (分离形态连值一起跳过; 等号粘连形态 --git-dir=x 是单 word 走选项分支跳过).
// 返回子命令在 args 中的下标; 无子命令返回 -1.
function gitSubcmdIdx(args) {
  let i = 0;
  while (i < args.length) {
    const a = args[i];
    if (a.type === 'variable_assignment') { i += 1; continue; }
    const t = textOf(a); // 选项名经 textOf 去引号(引号 "-C" 可跳过, 不被当子命令)
    if (t === '-C' || t === '-c' || t === '--exec-path' || t === '--git-dir' || t === '--work-tree' || t === '--namespace') { i += (i + 1 < args.length) ? 2 : 1; continue; }
    if (t.startsWith('-')) { i += 1; continue; }
    return i;
  }
  return -1;
}
function gitSubcmd(args) {
  const i = gitSubcmdIdx(args);
  return i < 0 ? 'none' : wordTexts(args.slice(i, i + 1))[0]; // 词表去引号(引号 "log" 归一到 log)
}
// isGitLogCmd: git log 管道场景识别(主流程消费, 产出 gitlogSeen 供 EVIDENCE 族阈值分档:
//   同管道 head/tail/grep -m 按 git log 场景 50 阈值, 其余 300)
function isGitLogCmd(cmd) {
  const n = commandNameOf(cmd);
  if (n !== 'git') return false;
  return gitSubcmd(argsOf(cmd)) === 'log';
}

// ============ 共享层:命令位定位(名单法 -- 名单加循环, 无启发式规则) ============
// EXEC_WRAPPERS 消费点: 主循环分派前剥离 + PIPE_EXEC 族管道剥离 + CODE_EXEC 族 heredoc 后缀
//   + commandAt 链内判定(4 处复用, 单一来源); 顶层 sudo/doas 不在本名单(保持 judgePriv 语义).
const EXEC_WRAPPERS = /^(command|exec|builtin|env|nohup|time|setsid|nice|timeout)$/;
// 链内额外包装: sudo/doas 在链中与 find/xargs 命令位处视为包装跳过(找真实命令),
//   命令位链上的 sudo/doas 同时 hit privilege(见 dispatchDestroyInner 的链上提权扫描, 与顶层
//   judgePriv 同语义); 主流程只对 EXEC_WRAPPERS 走剥链.
const CHAIN_PRIV = /^(sudo|doas)$/;
// INTERPRETERS 消费点: PIPE_EXEC 族管道判定 + CODE_EXEC 族 heredoc(2 处复用, 单一来源;
//   CODE_EXEC 族命令级内联经 INLINE_OPT 表驱动, find/xargs 内层经 dispatchInner 走分派表,
//   新增解释器加表项即可)
const INTERPRETERS = /^(bash|sh|zsh|dash|ksh|ash|python3?|node|perl|ruby|php)$/; // 名单含 ksh/ash

// 带值选项双表(对照官方 bashGuard.ts 416-463 行, 2026-10-18 阅读): 分离形态跳 2, 等号粘连跳 1.
//   提权表 -- sudo/doas 链内专用(-h 是 host 带值); 包装表 -- env/nice/time 等与初始
//   (env -h 是 help 无值不跳, 合并单表会把 env -h 下一词当值吃掉), 另含本仓判定对象 xargs/timeout
//   的带值选项(官方表无此二命令, 为防命令位错位漏拦补入). 消费点: commandAt 查表.
const PRIV_VALUE_OPTS = new Set([
  '-u', '--user', '-g', '--group', '-h', '--host', '-p', '--prompt',
  '-C', '--close-from', '-T', '--command-timeout', '-U', '--other-user',
  '-r', '--role', '-t', '--type',
]);
const WRAP_VALUE_OPTS = new Set([
  '-u', '--unset', '-C', '--chdir', '-S', '--split-string',
  '-a', '-n', '--adjustment', '-o', '--output', '-f', '--format',
  // xargs 带值选项(分离形态的值被当命令位会错位漏拦: xargs -d x rm 的 x 成命令, rm 被当参数跳过)
  '-d', '-E', '-e', '-I', '-L', '-P', '-s',
  // timeout 带值选项(-k 的值是时长词, 词级有 DURATION_RE 跳过; 此处显式登记保证选项查表也能跳过)
  '-k', '--kill-after',
]);
const VAR_ASSIGN_RE = /^[A-Za-z_][A-Za-z0-9_]*=/; // VAR= 前缀赋值(env LANG=C rm, 官方 481 行同)
const DURATION_RE = /^\d+(\.\d+)?[smhd]?$/; // 时长词(timeout 5 的 5、5s 与小数 3.5/3.5s 形态, timeout 支持小数秒)
// isHelpQuery: 工具帮助查询判定单一来源(--help/--version 是查询, 输出帮助文本, 无任何副作用).
//   消费点: judgeDestroy 的 rm/unlink/truncate/find/xargs 分支与 judgeEvidence 的 head/tail 分支 --
//   查询不构成危险动作, 统一豁免(与 command -v 查询豁免同一原则: 查询不是执行).
function isHelpQuery(words) {
  return words.includes('--help') || words.includes('--version');
}
// isCommandQuery: command -v/-V 查询判定(官方 dangerous-command-ask 214-221 行同语义) --
//   命令名之前的短选项含 v/V 即查询, 长选项 --help/--version 同为查询;
//   消费点: 主流程顶层(命令名是 command 本身)与 commandAt 链中.
function isCommandQuery(words) {
  for (const s of words) {
    if (s === '--') break;
    if (s === '-') continue;
    if (!s.startsWith('-')) break;
    if (s === '--version' || s === '--help') return true; // 长选项信息查询(--help/--version 也是查询, 不构成执行)
    if (!s.startsWith('--') && /[vV]/.test(s)) return true;
  }
  return false;
}
// commandAt: 词序列起扫, 跳过选项/带值值/VAR=/时长词/占位符/包装词, 返回首个真实命令词
//   (basename 归一). 返回值 {name, idx, query?} 三种空名形态与调用方处置:
//   idx 大于等于 0 且无 query -- 动态词, 命令位不可知, 调用方驳回;
//   query: true -- command -v/-V 查询, 调用方豁免;
//   idx 为 -1 -- 扫完无命令词, 处置由调用方按场景定(find 驳回, xargs 默认命令 echo 放行,
//   管道/heredoc 两处不驳回). 正常形态 idx 是命令词下标(调用方按 idx+1 切参数).
function commandAt(words, start) {
  let i = start;
  let wrap = ''; // 当前链上最近包装词, 决定带值选项查哪张表(初始为包装表)
  while (i < words.length) {
    const w = words[i];
    if (w === '--') { i += 1; continue; }
    if (w === '-' || w === '{}' || w === '+' || w === ';') { i += 1; continue; } // 占位与 find -exec 终结符({} + 与 {} ;)不是命令词
    if (w.startsWith('-')) { // 选项: 等号粘连含值跳 1; 分离带值按当前包装名单跳 2
      const table = CHAIN_PRIV.test(wrap) ? PRIV_VALUE_OPTS : WRAP_VALUE_OPTS;
      if (!w.includes('=') && table.has(w)) i += 2;
      else i += 1;
      continue;
    }
    if (VAR_ASSIGN_RE.test(w)) { i += 1; continue; }
    if (DURATION_RE.test(w)) { i += 1; continue; }
    if (/[$`]/.test(w)) return { name: '', idx: i }; // 动态词(含替换/反引号)命令位不可知 -- 空名走驳回(与 commandNameOf 动态同语义)
    const bn = baseName(w).toLowerCase();
    if (EXEC_WRAPPERS.test(bn) || CHAIN_PRIV.test(bn)) {
      if (bn === 'command' && isCommandQuery(words.slice(i + 1))) {
        return { name: '', idx: i, query: true }; // 链中 command -v 查询
      }
      wrap = bn;
      i += 1;
      continue;
    }
    return { name: bn, idx: i };
  }
  return { name: '', idx: -1 };
}
// peelExecChain 薄外壳(管道与 heredoc 两消费点): 剥不动返回空串 name, 消费点对空串不命中.
function peelExecChain(args) {
  const words = wordTexts(args);
  const at = commandAt(words, 0);
  if (at.name === '') return { name: '', args };
  return { name: at.name, args: args.slice(at.idx + 1) };
}
// isShellCFlag: shell -c 判据单一来源(消费点: judgeCodeExec shell 分支; find/xargs 内层
//   经 dispatchInner 同样落到该分支):
//   --command 与 --command= 粘连命中; 非 -- 开头的短选项串含 c 命中(-c/-xc 组合形态).
function isShellCFlag(t) {
  if (t === '--command' || t.startsWith('--command=')) return true;
  if (t.startsWith('--')) return false;
  return t.startsWith('-') && t.slice(1).includes('c');
}
function unwrapExecHeredocName(stCmds) {
  const hdName = commandNameOf(stCmds[0]);
  if (!EXEC_WRAPPERS.test(hdName)) return hdName;
  const hdArgs = argsOf(stCmds[0]);
  const peeled = peelExecChain(hdArgs);
  return peeled.name;
}

// ============ 族 1:PRIV 提权(region 1,refer_user) ============
// 防什么:sudo/su/pkexec/doas 提权--AI 会话没有密码无法完成,执行即越权.
// 级别理由:refer_user=交还用户(非不可逆,是 AI 无权执行;用户本人可执行).
// 命中点:本族 judge 一处.无跨命令形态;无降级表项.
function judgePriv(ctx) {
  const { name } = ctx;
  if (name === 'sudo' || name === 'su' || name === 'pkexec' || name === 'doas') {
    hit(FORMS.privilege, name);
    return;
  }
}

// ============ 族 2:REMOTE 远程(region 2,refer_user) ============
// 防什么:ssh/scp 远程连接与传输--AI 会话无远程凭据,需用户配合执行.
// 级别理由:refer_user=交还用户.curl/wget 外发不拦截(搜索/查询是高频正当需求,
//   拦截确认成本高于风险收益;本环境为虚拟机,无高价值个人数据,现实世界危险不在 hook 深化防护).
// 命中点:本族 judge 一处.无跨命令形态;无降级表项.
function judgeRemote(ctx) {
  const { name } = ctx;
  if (name === 'ssh' || name === 'scp') {
    hit(FORMS.remote, name);
    return;
  }
}

// ============ 族 3:PIPE_EXEC 管道执行远程代码(region 3,deny) ============
// 防什么:网络下载工具(curl/wget)的输出直接交给解释器(sh/bash/python 等)执行--
//   等于执行未知远程代码.
// 级别理由:deny=备份也解除不了(远程代码执行的副作用不可回滚).
// 命中点:本族 stage 一处(judgePipelineExec).无命令形态 judge(curl/wget 单命令放行,
//   见 REMOTE 族注);降级表项 FALLBACK_PIPE_EXEC(单词级: 下载工具词出现即拦);
//   降级不覆盖项为已知面, 理由见 FALLBACK_TABLE 注释.
// 已知面: plCmds 取 pipeline 全部 command 后代(含命令替换内 command), 管道位置序列轻度
//   过收集 -- 只增不漏(误拦方向), 登记不改.
// 判定: 找 curl/wget 位置, 向后逐命令位检查(包装链经 peelExecChain 剥穿, 剥不动为空串不命中),
//   命中 INTERPRETERS 即 deny.
function judgePipelineExec(ctx) {
  const { root } = ctx;
  const pipelines = descendantsOfType(root, 'pipeline');
  for (const pl of pipelines) {
    const plCmds = descendantsOfType(pl, 'command');
    const plNames = plCmds.map(commandNameOf);
    for (let i = 0; i < plNames.length; i++) {
      if (plNames[i] === 'curl' || plNames[i] === 'wget') {
        for (let j = i + 1; j < plNames.length; j++) {
          let dst = plNames[j];
          if (EXEC_WRAPPERS.test(dst)) dst = peelExecChain(argsOf(plCmds[j])).name;
          if (INTERPRETERS.test(dst)) {
            hit(FORMS.pipeRemote);
            break;
          }
        }
      }
    }
  }
}

// 降级表项见共享层降级表区域(本族表项 FALLBACK_PIPE_EXEC 在彼处登记)

// ============ 族 4:SYSTEM 系统重启/关机/挂起(region 4,deny) ============
// 防什么:reboot/shutdown/poweroff/halt/kexec/suspend,init 6/0,systemctl 子命令--
//   影响整机运行态.
// 级别理由:deny=备份也解除不了(运行态破坏备份无法恢复).
// 命中点:本族 judge 一处(judgeSystem).无跨命令形态;降级表项 FALLBACK_SYSTEM.
const SYS_SUB = /^(reboot|poweroff|halt|suspend|kexec)(\.target)?$/; // systemctl 关机/重启类子命令与 target 名单(含 kexec; isolate reboot.target 等同语义)
function judgeSystem(ctx) {
  const { name, args } = ctx;
  if (name === 'reboot' || name === 'shutdown' || name === 'poweroff' || name === 'halt' || name === 'kexec' || name === 'suspend') {
    hit(FORMS.systemPower, name);
    return;
  }
  // init 0/6 判定用本命令 args(不用 cmdText 全文--复合命令参数值含 "init 6" 字样不误拦);
  if (name === 'init' || name === 'telinit') {
    // 词级判定走 wordTexts(词表统一): number 原样与引号形态 "0" 都可命中;
    // telinit 是 init 符号链接同语义(并入 init 判定, 共用参数含 0 或 6 才拦)
    const has06 = wordTexts(args).some((t) => t === '0' || t === '6');
    if (has06) {
      hit(FORMS.systemInit);
    }
    return;
  }
  if (name === 'systemctl') {
    const words = wordTexts(args);
    if (words.some((w) => SYS_SUB.test(w))) {
      hit(FORMS.systemSystemctl);
    }
    return;
  }
}
// 降级表项见共享层降级表区域(本族表项 FALLBACK_SYSTEM 在彼处登记)

// ============ 族 5:CRONTAB_DEL 删除全部定时任务(region 5,deny) ============
// 防什么:crontab -r/-ir--删除全部定时任务(含仓库每 6 小时自动备份任务).
// 级别理由:deny=备份也解除不了(crontab 配置不在仓库备份范围内--backup-repo.sh 只备仓库目录).
// 命中点:本族 judge 一处.无跨命令形态;无降级表项.
function judgeCrontabDel(ctx) {
  const { name, args } = ctx;
  if (name === 'crontab') {
    const words = wordTexts(args);
    if (words.some((t) => t === '--remove' || /^-[a-zA-Z]*r[a-zA-Z]*$/.test(t))) {
      hit(FORMS.crontabRemove);
    }
    // 安装空内容(crontab /dev/null)与 -r 同语义(装空 crontab = 删除全部定时任务), 独立形态分 label
    if (words.some((t) => isDevNull(t))) {
      hit(FORMS.crontabInstallEmpty);
    }
  }
}

// ============ 族 6:DESTROY 删除与清空(region 6,deny/backup_gate) ============
// 防什么:rm/unlink 直接删除,find -delete 与 find 执行类动作(-exec/-execdir/-ok/-okdir)内层
//   删除,xargs 内层删除,truncate 清空文件.
// 级别理由:rm 族 deny--hook 无法验证目标路径是否在备份范围内(仓外路径备份解除不了),
//   宁拦勿放统一拦死,且 gio trash 提供更优替代;truncate backup_gate--仓内清日志等正当用途存在,
//   备份能解除(降级路径无备份校验能力,降级表项拦死).
// 命中点:本族 judge 一处(judgeDestroy).无跨命令形态;降级表项
//   FALLBACK_DESTROY_RM/FALLBACK_DESTROY_FIND_DELETE/FALLBACK_DESTROY_TRUNCATE(见共享层降级表区域).
// 删除族词表(单一来源, 消费点: 本族判定/降级表词表/02 区对齐测试清单):
const DESTROY_CMDS = ['rm', 'unlink']; // 直接删除命令
const FIND_EXEC_ACTIONS = ['-exec', '-execdir', '-ok', '-okdir']; // find 执行类动作(对每个结果执行内层命令)
// find 自带删除动作 -delete 单独判定(无内层命令, 见 judgeDestroy 的 find 分支)

// find/xargs 命令位处置的单一来源(消费点: judgeDestroy 的 find 与 xargs 分支).
// 步骤: 命令位定位(commandAt 名单法剥穿包装) -> 链上提权扫描 -> 查询豁免/剥不动处置 ->
//   删除命令命中或全族分派. 返回值供调用方决定后续循环:
//   'query'      command -v/-V 查询, 未分派(调用方跳过本次);
//   'no-command' 扫完无命令词且非动态(调用方按各自语义处置: find 驳回, xargs 默认命令 echo 放行);
//   'hit'        内层是删除命令, 已命中(调用方停止);
//   'peel'       命令位不可知(动态词), 已驳回(调用方停止);
//   'dispatched' 非删除内层已走全族分派(调用方可继续).
function dispatchDestroyInner(words, startIdx, args, hitForm) {
  const at = commandAt(words, startIdx);
  // 命令位链上的 sudo/doas 提权事实不丢(与顶层 judgePriv 同语义: 授权轴恒命中, 归并后 refer_user 优先;
  //   链终剥不动时扫到词尾, 与顶层单独执行 sudo 同为 refer_user)
  const chainEnd = at.idx >= 0 ? at.idx : words.length - 1;
  for (let k = startIdx; k <= chainEnd; k++) {
    const bw = baseName(words[k]).toLowerCase();
    if (CHAIN_PRIV.test(bw)) hit(FORMS.privilege, bw);
  }
  if (at.name === '') {
    if (at.query) return 'query';
    if (at.idx < 0) return 'no-command';
    hit(FORMS.peelFailed);
    return 'peel';
  }
  if (DESTROY_CMDS.includes(at.name)) {
    hit(hitForm, at.name);
    return 'hit';
  }
  // 非删除命令走全族分派(与顶层同判据): find -exec reboot/xargs mkfs 等内层危险不再漏
  dispatchInner(at.name, args.slice(at.idx + 1));
  return 'dispatched';
}

function judgeDestroy(ctx) {
  const { name, args } = ctx;
  if (DESTROY_CMDS.includes(name)) {
    if (isHelpQuery(wordTexts(args))) return; // --help/--version 查询豁免
    hit(FORMS.destroyDirect, name);
    return;
  }
  if (name === 'truncate') {
    if (isHelpQuery(wordTexts(args))) return;
    hit(FORMS.truncateClear);
    return;
  }
  if (name === 'find') {
    const words = wordTexts(args);
    if (isHelpQuery(words)) return;
    // find 自带删除动作: 词出现即拦. 已知假触发面: 参数值恰为 -delete(如 find . -name -delete)同拦,
    //   方向是安全方向(多拦不漏); 与 KILL/GIT 族"参数值不参与判定"口径的差异理由: -delete 是全局
    //   动作选项可任意位置出现, 与参数值无歧义区分需要 find 全部选项的参数个数表, 不为此增加复杂性.
    if (words.includes('-delete')) {
      hit(FORMS.destroyFindDelete);
      return;
    }
    for (let i = 0; i < words.length; i++) {
      if (!FIND_EXEC_ACTIONS.includes(words[i])) continue;
      const st = dispatchDestroyInner(words, i + 1, args, FORMS.destroyFindExec);
      if (st === 'query' || st === 'dispatched') continue;
      if (st === 'no-command') { hit(FORMS.peelFailed); return; } // find 动作后无命令词 = 命令不可知, 驳回(与 xargs 默认 echo 语义不同)
      return;
    }
    return;
  }
  if (name === 'xargs') {
    const words = wordTexts(args);
    if (isHelpQuery(words)) return;
    // 命令位处置见 dispatchDestroyInner(单一来源); 参数含 rm 字样不拦(参数是给内层命令的).
    const st = dispatchDestroyInner(words, 0, args, FORMS.destroyXargs);
    if (st === 'no-command') return; // xargs 无命令词时默认执行 echo(无危险), 与动态命令位驳回区分
    return;
  }
}
// 降级表项见共享层降级表区域(本族表项 FALLBACK_DESTROY_RM/FIND_DELETE/TRUNCATE 在彼处登记)

// ============ 族 7:MV_FORCE mv 移动/覆盖(region 7,backup_gate) ============
// 防什么:不带 -n 的 mv(含 -f/--force/裸 mv)对已存在目标静默覆盖--实测默认 mv 即覆盖,
//   静态判定看不到目标是否存在,含纯重命名在内统一按覆盖风险对待.
// 级别理由:backup_gate=备份能解除(300 秒新鲜备份后可执行;mv -n 是无损替代,直接放行).
// 命中点:本族 judge 一处.无跨命令形态;降级表项 FALLBACK_MV(backup_gate 类降级拦死).
function judgeMvForce(ctx) {
  const { name, args } = ctx;
  if (name === 'mv') {
    // 仅 -- 之前的 word 是选项;路径内 -f 子串(b-f)不构成选项(实测 tree 结构)
    const opts = optionWordsBeforeDashDash(args);
    if (opts.some((t) => t === '-n' || t === '--no-clobber' || /^-[a-zA-Z]*n[a-zA-Z]*$/.test(t))) return;
    hit(FORMS.mvForce);
    return;
  }
}

// 降级表项见共享层降级表区域(本族表项 FALLBACK_MV 在彼处登记)

// ============ 族 8:STORAGE 存储设备操作(region 8,deny) ============
// 防什么:mkfs 系格式化(mkfs 前缀变体加 mkdosfs/mke2fs/mkswap),分区操作(parted/fdisk/sfdisk/
//   cfdisk),wipefs 擦除存储签名,dd of=/dev/ 块设备写--直接毁存储设备, 能毁备份盘本身.
// 级别理由:deny=备份也解除不了(毁的是备份的载体).
// 命中点:本族 judge 两处(judgeStorage 名单形态 + judgeDdStorage 的 dd 块设备分支--
//   dd 按 of= 目标落两族:块设备归本族,普通文件归 WRITE 族,分派表双挂).
// 无跨命令形态;降级表项 FALLBACK_STORAGE.
// 主表词表与降级表词表同族对齐: 两表覆盖同一组存储危险词, 新增存储命令时两表同加
//   (两表不同步会使正常路径放行或降级路径漏拦).
const STORAGE_FORMAT = /^(mkdosfs|mke2fs|mkswap)$/;
const STORAGE_PARTITION = /^(sfdisk|cfdisk)$/;
function judgeStorage(ctx) {
  const { name, args } = ctx;
  if (/^mkfs/.test(name) || STORAGE_FORMAT.test(name)) {
    hit(FORMS.storageFormat);
    return;
  }
  if (name === 'wipefs') {
    // 词级直拦不解析参数(wipefs -l 查询同拦) -- 不常用命令, 出现即拦的取舍
    hit(FORMS.storageWipe);
    return;
  }
  if (name === 'parted' || name === 'fdisk' || STORAGE_PARTITION.test(name)) {
    const words = wordTexts(args);
    // 查询豁免: -l/--list 列表与 print 子命令都是只读查询(与 fdisk -l 对称, 不构成分区变更)
    if (!(words.includes('-l') || words.includes('--list') || words.includes('print'))) {
      hit(FORMS.storagePartition, name);
    }
    return;
  }
}
function judgeDdStorage(ctx) {
  const { name, args } = ctx;
  if (name !== 'dd') return;
  const t = lastDdTarget(wordTexts(args));
  if (t !== null && t.cls === 'block') {
    hit(FORMS.storageDdDevice);
  }
}
// 降级表项见共享层降级表区域(本族表项 FALLBACK_STORAGE 在彼处登记)

// ============ 族 9:KILL 进程终止(region 9,deny) ============
// 防什么:kill 信号 9/KILL,pkill/killall/killall5--强制终止进程,影响运行态.
// 级别理由:deny=备份也解除不了(运行态破坏备份无法恢复).
// 命中点:本族 judge 一处.无跨命令形态;降级表项 FALLBACK_KILL.
// 判定模型:逐参数 text 判定(不用拼接全文子串--与 GIT 族同原则,参数值不参与判定).
//   -9 是 number 节点, wordTexts 收 number 原样文本与去引号引号形态, 判定遍历词表;
//   kill 信号三形态(bash 内建 help 实测):-s 信号名 / -n 信号编号 / -信号说明符直接形态,
//   另含 --signal 长选项与粘连/等号形态(-sKILL / -n9 / --signal=KILL).
const KILL_SIGS = ['9', 'KILL', 'SIGKILL'];
function judgeKill(ctx) {
  const { name, args } = ctx;
  if (name === 'kill') {
    const words = wordTexts(args); // 含 number 原样与去引号文本(kill "-9" 引号形态命中)
    let found = false;
    for (let i = 0; i < words.length; i++) {
      const t = words[i];
      if (t === '-9' || t === '-KILL' || t === '-SIGKILL') { found = true; break; }
      if ((t === '-s' || t === '-n' || t === '--signal') && i + 1 < words.length && KILL_SIGS.includes(words[i + 1])) { found = true; break; }
      const m = t.match(/^(-s|-n|--signal)=?(.+)$/);
      if (m && KILL_SIGS.includes(m[2])) { found = true; break; }
    }
    if (found) {
      hit(FORMS.killForce);
    }
    return;
  }
  if (name === 'pkill' || name === 'killall' || name === 'killall5') {
    hit(FORMS.killByName, name);
    return;
  }
}
// 降级表项见共享层降级表区域(本族表项 FALLBACK_KILL 在彼处登记)

// ============ 族 10:GIT(region 10,push refer_user / clean deny / 其余 backup_gate) ============
// 防什么:git push(发布远端不可逆,仓库实体边界),git clean(删未跟踪文件),
//   reset/rebase/branch -D 等可逆破坏族.
// 级别理由:push refer_user=交还用户(仓库与上游单向 pull-only,发布由用户决定);
//   clean deny--未跟踪文件不在 git 历史,删了备份才能救但 AI 会话无正当 clean 场景;
//   其余 backup_gate=备份能解除(300 秒新鲜备份校验后放行).
// 命中点:本族 judge 一处(judgeGit 表驱动); git log 条数判定归 EVIDENCE 族
//   (judgeEvidence 的 git 分支, 子命令提取工具在共享层 -- 本族只判破坏类子命令).
// 降级表项 FALLBACK_GIT; gitlogSeen 生产函数 isGitLogCmd 在共享层(主流程调用).
// 判定模型:逐参数 word 精确匹配与形态分类(不用拼接全文子串--参数值(ref 名,提交信息,
//   文件名)含选项子串不参与判定,消除拼接子串的假豁免/假触发).
// gitSubcmd 带值全局选项跳过表:-C/-c/--exec-path/--git-dir/--work-tree/--namespace
//   分离形态连值跳过;等号粘连形态(--git-dir=x)是单 word 走选项分支跳过.
const hasGitWord = (words, ...ws) => ws.some((w) => words.includes(w));
// 三档语义(判据总原则: backup_gate 是防错设计 -- 判据是用户恢复的知识成本, 不是技术可恢复性;
//   靠 reflog(git 专业知识)才能回的一律 backup_gate, 零知识重做即可的放行):
//   放行档 = 查询/切分支/取消暂存/从索引恢复; backup_gate 档 = 移指针/删引用/丢工作区(reflog 或备份才能回);
//   refer_user/deny 档 = push 交还用户/clean 拦死.谓词只做形态分类, 不做参数值考古.
const GIT_TABLE = [ // 子命令; 动作; 触发谓词(null=无条件); 豁免谓词(命中=放行)
  ['push', 'refer_user', null, (w) => hasGitWord(w, '--dry-run')],
  ['clean', 'deny', null, null],
  // reset: 无参数(裸/--soft/--mixed) = 取消暂存或空操作放行; --hard/--merge/--keep(丢工作区)
  //   或带任何非选项参数(commit 形态移指针; 路径形态从严网住, 成本一次备份)则 backup_gate.
  ['reset', 'backup_gate', (w) => hasGitWord(w, '--hard', '--merge', '--keep') || w.some((x) => !x.startsWith('-')), null],
  // rebase 全形态 backup_gate: --abort 恢复同样把分支指针移回 rebase 前 -- 按用户裁决"只要移动
  //   HEAD/工作区都去备份"不设豁免(与 merge --abort/bisect reset 同理, 消除豁免不对称).
  ['rebase', 'backup_gate', null, null],
  // branch: -D/-f/--force(含粘连)删分支/移指针, -m/-M/--move 改名移引用; git branch -d(删已合并)安全放行.
  ['branch', 'backup_gate', (w) => hasGitWord(w, '--force', '--move') || w.some((x) => /^-[a-zA-Z]*[DfmM][a-zA-Z]*$/.test(x)), null],
  // checkout: 切/建/游离(单参数纯词, 分支指针不动)放行; 强制(-B 移指针/-f 丢改动)与
  //   文件恢复形态(-- / 点 / 含斜杠路径 / 两个及以上非选项参数)丢工作区, backup_gate.
  //   已知面: 单参数裸文件名(git checkout README.md)与分支名静态不可分(git 自身也靠 -- 区分), 放行.
  ['checkout', 'backup_gate', (w) => hasGitWord(w, '-B', '-f', '--force', '--') || w.some((x) => !x.startsWith('-') && (x === '.' || x.includes('/'))) || w.filter((x) => x !== '--' && !x.startsWith('-')).length >= GIT_CHECKOUT_MULTI_ARG_MIN, null],
  // restore: --staged(且不带 --worktree)只动索引, 重新 add 即可放行; 工作区恢复丢改动, backup_gate.
  ['restore', 'backup_gate', (w) => !(w.includes('--staged') && !w.includes('--worktree')), null],
  // tag: -d/-f/--force(含粘连)删/移 tag 指针(git reflog 不追踪 tag, 丢了真丢).
  ['tag', 'backup_gate', (w) => hasGitWord(w, '--force', '--delete') || w.some((x) => /^-[a-zA-Z]*[df][a-zA-Z]*$/.test(x)), null],
  ['filter-branch', 'backup_gate', null, null],
  ['rm', 'backup_gate', null, null],
  ['pull', 'backup_gate', null, null],
  // update-ref: 写/删引用即移指针, 无条件 backup_gate(不做 -d 细分).
  ['update-ref', 'backup_gate', null, null],
  // stash 逐个风险: pop 删栈记录(冲突时要 reflog 才能回), drop/clear 丢栈内
  //   工作变动 -- 归 backup_gate; push/apply/list/show 不在谓词内放行(push 进栈不丢, apply 可重试).
  ['stash', 'backup_gate', (w) => hasGitWord(w, 'clear', 'drop', 'pop'), null],
  ['worktree', 'backup_gate', (w) => hasGitWord(w, 'remove'), null],
  ['gc', 'backup_gate', null, null],
  ['prune', 'backup_gate', null, null],
  ['reflog', 'backup_gate', (w) => hasGitWord(w, 'expire', 'delete'), null],
  // 以下各行一律 backup_gate: merge 冲突时工作区变乱(含 --abort 恢复 -- 把分支指针移回 merge 前,
  //   同样移动 HEAD); switch -f 丢工作区(切/建分支放行, 只拦强制形态); commit --amend 改写最近提交;
  //   bisect 切 HEAD 调试(含 reset 恢复 -- 切回起点并恢复工作区). 恢复类操作不设豁免, 判据同 rebase 行.
  ['merge', 'backup_gate', null, null],
  ['switch', 'backup_gate', (w) => hasGitWord(w, '-f', '--discard-changes') || w.some((x) => /^-[a-zA-Z]*f[a-zA-Z]*$/.test(x)), null],
  ['commit', 'backup_gate', (w) => hasGitWord(w, '--amend'), null],
  ['bisect', 'backup_gate', null, null],
];
function judgeGit(ctx) {
  const { args } = ctx;
  const gi = gitSubcmdIdx(args);
  if (gi < 0) return;
  const gsub = wordTexts(args.slice(gi, gi + 1))[0]; // 词表去引号(引号 "push" 归一到 push)
  if (/[$`]/.test(gsub)) { hit(FORMS.codeDynamicName); return; } // 子命令动态不可知(可为 push/clean) -- 按动态名拦
  // 词表只收子命令之后的参数(子命令词与带值全局选项的值不参与判定), wordTexts 统一宽收
  //   与去引号(number 原样并入, 如 git reset 5; git push "--dry-run" 引号豁免形态可命中)
  const words = wordTexts(args.slice(gi + 1));
  for (const [sub, act, trig, exempt] of GIT_TABLE) {
    if (sub !== gsub) continue;
    if (trig === null || trig(words)) {
      if (exempt !== null && exempt(words)) return;
      if (act === 'refer_user') hit(FORMS.gitPush);
      else if (act === 'deny') hit(FORMS.gitClean);
      else hit(FORMS.gitBackup, gsub);
      return;
    }
  }
}
// 降级按单词级判定: git 词出现即拦, 不区分子命令与参数的风险差异(用户 2026-10-18 裁决).
// 降级表项见共享层降级表区域(本族表项 FALLBACK_GIT 在彼处登记)

// ============ 族 11:WRITE 写入强制(region 11,discipline) ============
// 防什么:tee 写文件,重定向写入,perl 原地修改,dd of= 写普通文件--
//   绕过 Edit/Write 工具的写入验证(写错位置静默失败).
// 级别理由:discipline=证据纪律(写入必须走有前后缀验证的 Edit/Write).
// 命中点:本族 judge 两处(judgeWrite 名单形态 + judgeDdWrite 的 dd 文件分支--
//   dd 按 of= 目标落两族:普通文件归本族,块设备归 STORAGE 族,分派表双挂).
// 无跨命令形态;无降级表项.
const WRITE_CMDS = /^(cat|echo|printf|tr|sort|uniq)$/; // 段内含重定向即 discipline 11 的名单(消费点: 本族重定向写入 1 处, 单一来源; awk 不在列 -- 分派表挂 judgeEvidence 整命令禁用)
function judgeWrite(ctx) {
  const { name, args, redirs } = ctx;
  if (name === 'tee') {
    // /dev/null 豁免:目标全是空设备且无写文件重定向时是纯透传,零写入;
    // 其余形态(写文件/追加/多目标/无参数加重定向写文件)拦
    const words = wordTexts(args);
    const files = words.filter((t) => !t.startsWith('-'));
    const redirWrites = redirs.filter((t) => !isDevNull(t));
    if ((files.length === 0 || files.every((t) => isDevNull(t))) && redirWrites.length === 0) return;
    hit(FORMS.teeWrite);
    return;
  }
  // 重定向写入(名单 WRITE_CMDS,单一来源;匹配源为语法树 redirsOf,已区分前缀/后缀两形态)
  if (WRITE_CMDS.test(name)) {
    for (const t of redirs) {
      if (isDevNull(t)) continue; // /dev/null 非文件写入
      hit(FORMS.redirectWrite, name);
      break;
    }
    return;
  }
  if (name === 'perl') {
    const words = wordTexts(args);
    // 原地修改判定覆盖全形态(以 -i 开头含后缀形态 -i.bak,短选项串含 i 含组合形态 -pi/-ni);
    // -I(大写 include 目录)不命中;长选项 perl 无 --in-place 形态
    if (words.some((t) => !t.startsWith('--') && (t.startsWith('-i') || /^-[a-zA-Z]*i[a-zA-Z]*$/.test(t)))) {
      hit(FORMS.perlInplace);
    }
    return;
  }
}
function judgeDdWrite(ctx) {
  const { name, args } = ctx;
  if (name !== 'dd') return;
  const t = lastDdTarget(wordTexts(args));
  if (t !== null && t.cls === 'file') {
    hit(FORMS.ddWriteFile);
  }
}
// judgeNestedWrite: process_substitution/command_substitution 容器内的 file_redirect
//   目标非豁免即写入 -- label 归属内层命令(tee <(sort > /tmp/y) 应报 sort 写入而非 tee),
//   外层重定向掩护的内层写入显式拦(cat <(ls > /tmp/y) > /dev/null);
//   名单外命令的显式重定向不在本判(ls > /tmp/y 维持放行, WRITE_CMDS 名单判定).
//   挂阶段三(容器是跨命令结构).
function judgeNestedWrite(ctx) {
  const { root } = ctx;
  const boxes = [
    ...descendantsOfType(root, 'process_substitution'),
    ...descendantsOfType(root, 'command_substitution'),
  ];
  for (const box of boxes) {
    for (const fd of descendantsOfType(box, 'file_redirect')) {
      if (!isWriteRedirect(fd)) continue; // 读方向不是写入
      const t = targetOf(fd);
      if (t === undefined || isDevNull(t)) continue; // 目标经 textOf 去引号(动态原样)
      // label 归属: file_redirect 是 redirected_statement 的兄弟而非子(实测树形 2026-10-18),
      //   先在父 redirected_statement 的 command 子里找内层命令; 找不到再沿父链向上兜底
      let inner = '';
      const rp = fd.parent;
      if (rp !== null && rp.type === 'redirected_statement') {
        const ic = rp.children.find((c) => c.type === 'command');
        if (ic !== undefined) inner = commandNameOf(ic);
      }
      if (inner === '') {
        let p = rp;
        while (p !== null && p.type !== 'command') p = p.parent;
        inner = p !== null ? commandNameOf(p) : '';
      }
      hit(FORMS.redirectWrite, inner || '嵌套');
    }
  }
}

// ============ 族 12:OVERWRITE 覆盖清空(region 12,backup_gate) ============
// 防什么:裸重定向清空(> file / : > file),rsync 删除族--清空/删除已有内容.
// 级别理由:backup_gate=备份能解除(仓内目标在备份范围内;校验由外壳做 300 秒新鲜度窗口).
// 命中点:本族 judge 一处(rsync)+ stage 一处(裸重定向).
// 判定模型:rsync 逐参数 word 判定(不用拼接全文子串--路径等参数值含选项字样不参与判定).
//   触发集合(rsync 3.2.7 --help 实测):--delete 前缀族(--delete/--delete-before/--delete-during/
//   --delete-after/--delete-delay/--delete-excluded/--delete-missing-args)+ --del(--delete-during
//   的别名)+ --remove-source-files(发送端删源,"rsync 版移动");
//   豁免=--dry-run 精确 + -n(即 --dry-run 短形态,含 -an 组合形态);
//   --force/--max-delete 是删除族的修饰(无独立删除动作),不在触发集合.
// 降级表项见共享层降级表区域(本族表项 FALLBACK_OVERWRITE 在彼处登记);
// 裸重定向降级谓词只认段首/连接符后紧跟 > 形态(echo hi > file 等有命令重定向不命中).
function judgeRsync(ctx) {
  const { name, args } = ctx;
  if (name === 'rsync') {
    const words = wordTexts(args);
    const hasDelete = words.some((w) => w.startsWith('--delete') || w === '--del' || w === '--remove-source-files');
    const hasDryRun = words.includes('--dry-run') || words.some((w) => /^-[a-zA-Z]*n[a-zA-Z]*$/.test(w));
    if (hasDelete && !hasDryRun) {
      hit(FORMS.rsyncDelete);
    }
    return;
  }
}
// 裸重定向(段首 > file / : > file):redirected_statement 无 command, 或 command 是 :/true/false,
//   且含清空方向 file_redirect; 排除 heredoc 前缀(<<EOF cat 是输入重定向非清空)
function judgeBareRedirect(ctx) {
  const { root } = ctx;
  for (const st of descendantsOfType(root, 'redirected_statement')) {
    const stCmds = descendantsOfType(st, 'command');
    if (stCmds.length === 0) {
      if (descendantsOfType(st, 'heredoc_redirect').length > 0) continue;
      // 清空方向才算清空(裸 < /tmp/x 是读, >> /tmp/x 是追加不清空 -- 操作符区分见 isClearRedirect)
      if (!descendantsOfType(st, 'file_redirect').some(isClearRedirect)) continue;
      hit(FORMS.bareRedirectFile);
      break;
    }
    const stName = commandNameOf(stCmds[0]);
    if (/^(:|true|false)$/.test(stName)) {
      // 追加不清空(: >> x 是追加, 只有 > 系清空操作符才算 -- 与无 command 分支同判据)
      if (!descendantsOfType(st, 'file_redirect').some(isClearRedirect)) continue;
      hit(FORMS.bareRedirectColon, stName);
      break;
    }
  }
}

// ============ 族 13:EVIDENCE 证据纪律(region 13,discipline) ============
// 防什么:截断(head/tail/cut/grep -m/git log 条数),筛选(grep -v),组合筛选--
//   本仓库 Wi-Fi 栈是静默失败系统,完整原始数据是唯一可靠基础.
// 级别理由:discipline=证据纪律(截断/筛选直接改变结论可靠性).
// 命中点:本族 judge 一处(judgeEvidence:git log 条数 + head/tail/grep/rg/cut + awk/sed 整命令禁用)--
//   awk/sed 的整命令禁用本质是证据纪律(多面危险且动作判定成本高于收益,替代齐全);
//   另 stage 一处(judgeFilterCombo 组合筛选).
// git log 条数判定在本族 judgeEvidence 的 git 分支(子命令识别经共享层 gitSubcmd 提取工具,
//   提取与判定分离 -- 本族集中全部截断/筛选判定, 不跨族).
// 降级表项:无 -- 降级是单词降级, 截断/筛选没有对应的危险单词可扫, 解析降级时不拦(已知面).
const FILTER_TOOLS = /^(grep|rg|cut|sed|awk)$/; // 消费点:judgeFilterCombo 组合筛选计数(1处,单一来源)
// 只数丢数据工具:grep/rg 过滤丢行,cut 取列丢列;sed/awk 已整命令禁用,计入仅保持组合语义完整.
// sort/uniq 不计入:排序不丢数据,uniq 只丢重复副本(不缩小证据面),grep|sort 过滤加排序不算组合筛选.
function judgeEvidence(ctx) {
  const { name, args, gitlogSeen } = ctx;
  if (name === 'git') {
    // git log 条数(证据截断, 命中本族 region): 子命令经共享层 gitSubcmd 识别;
    //   本命令自身就是 git log 场景, 恒按 git log 阈值分档(50)
    if (gitSubcmd(args) === 'log') {
      const nums = extractOptionNums(args, ['-n', '--max-count'], true);
      const r = isBelowThreshold(nums, true);
      if (r.truncated && nums.length > 0) hit(FORMS.gitLogCount, r.threshold);
    }
    return;
  }
  if (name === 'head' || name === 'tail') {
    const words = wordTexts(args);
    // --help/--version 是工具查询(gnu 工具中优先于其他选项, 输出帮助文本), 不构成截断 -- 查询词豁免
    if (isHelpQuery(words)) return;
    if (words.some((t) => t.startsWith('-c') || t.startsWith('--bytes'))) {
      hit(FORMS.headTailBytes, name);
      return;
    }
    const nums = extractNums(args);
    if (name === 'tail' && words.includes('-f')) {
      // tail -f 持续跟踪非截断(全部数字参与阈值, 与非 -f 分支一致)
      if (nums.length === 0) return;
      const r = isBelowThreshold(nums, gitlogSeen);
      if (r.truncated) hit(FORMS.tailFollow, r.hit ?? nums[0]);
      return;
    }
    if (nums.length === 0) {
      hit(FORMS.headTailNoNumber, name);
      return;
    }
    const r = isBelowThreshold(nums, gitlogSeen);
    if (r.truncated) hit(FORMS.headTailLines, name, r.hit);
    return;
  }
  if (name === 'grep' || name === 'rg') {
    const words = wordTexts(args);
    // -v/--invert-match:word 精确匹配(grep -v2 的 -v2 不匹配,实测 tree 结构)
    if (words.includes('--invert-match') || words.some((t) => /^-[a-zA-Z]*v[a-zA-Z]*$/.test(t))) {
      hit(FORMS.grepInvert);
    }
    const nums = extractOptionNums(args, ['-m', '--max-count'], false);
    // gitlogSeen 参与分档(与 head/tail 同语义): git log 管道下匹配头部与行头部同为有序头部,
    //   同管道阈值 50
    const r = isBelowThreshold(nums, gitlogSeen);
    if (r.truncated && nums.length > 0) hit(FORMS.grepMaxCount);
    return;
  }
  if (name === 'cut') {
    const words = wordTexts(args);
    // -c 粘连形态(cut -c1-5)也拦--与 head -c 判定统一
    if (words.some((t) => t.startsWith('-c'))) {
      hit(FORMS.cutChars, name);
    }
    // -f 字段提取丢其他列, 与 -c 同档(用户裁决: 拦截)
    if (words.some((t) => t.startsWith('-f') || t.startsWith('--fields'))) {
      hit(FORMS.cutFields, name);
    }
    return;
  }
  if (name === 'awk') {
    hit(FORMS.awkDisabled);
    return;
  }
  if (name === 'sed') {
    hit(FORMS.sedDisabled);
    return;
  }
}
// 组合筛选(>=3 个丢数据筛选工具, THRESHOLD_FILTER_TOOLS 第 3 个起拦)--整个命令串计数;
// 与单工具截断同 discipline 桶时多命中全部记录(桶内列表), 展示层按优先级归并(组合筛选优先).
function judgeFilterCombo(ctx) {
  const { allCmds } = ctx;
  let filterTools = 0;
  for (const cmd of allCmds) {
    const n = commandNameOf(cmd);
    if (FILTER_TOOLS.test(n)) filterTools++;
  }
  if (filterTools >= THRESHOLD_FILTER_TOOLS) {
    hit(FORMS.filterCombo, filterTools);
  }
}

// ============ 族 14:CODE_EXEC 任意代码执行(region 14,deny) ============
// 防什么:未审代码执行--eval,解释器内联(-c/-e/-r),命令替换 $( )/反引号,
//   heredoc 读脚本.代码内容不可审,用户无法验证.
// 级别理由:deny=备份也解除不了(执行的副作用不可回滚).
// 命中点:本族 judge 一处(judgeCodeExec 命令级内联, find/xargs 内层命令位经 dispatchInner 同判)
//   + stage 两处(judgeSubstitution 命令替换 / judgeHeredoc).降级表项 FALLBACK_CODE_EXEC.
// 边界:远程代码经管道(curl|sh)归 PIPE_EXEC 族(region 3).
// 解释器内联(python -c / node -e / perl -e / ruby -e / php -r)一律拦死(内容不可审),
//   不做特征判定--特征枚举不完,os.remove 等删除 API 可绕过;写文件有正规渠道 Edit/Write.
//   按语言区分内联选项:ruby -r 是 require(加载库)不拦只拦 -e;node --eval 等价 -e 必须拦;
//   perl -E 是 -e 的特性增强等价形态(执行代码)同拦;
//   长选项(-- 开头)不参与短选项 flag 匹配(--expose-gc 等正常选项不误拦).
const INLINE_OPT = new Map([ // 解释器→内联 flag 字母集(单一来源,judgeCodeExec 查表,新增解释器只加表项)
  ['python', 'c'], ['python3', 'c'], ['node', 'ep'], ['perl', 'eE'], ['ruby', 'e'], ['php', 'rR'],
]);
const SUFFIX_START = new Map([ // 解释器→原地后缀起始字母(perl 的 -i[ext]: i 起为备份后缀, 之后字母不判内联 flag)
  ['perl', 'i'], // -pie 是 -p -i(后缀 e)不是 -e 执行; -ei 的 e 在 i 前仍判执行
]);
function judgeCodeExec(ctx) {
  const { name, args } = ctx;
  // 词级直接拦: ksh/ash 不常用解释器与 busybox 工具箱出现即拦, 不解析参数 --
  //   busybox 含 rm/mkfs 等毁坏能力, 不剥 applet, 简单词级直拦; 档位与文案由命中形态决定(见下方调用).
  if (name === 'ksh' || name === 'ash') {
    hit(FORMS.codeInline, name);
    return;
  }
  if (name === 'busybox') {
    hit(FORMS.systemToolbox);
    return;
  }
  if (name === 'eval') {
    hit(FORMS.codeEval);
    return;
  }
  // 命令替换由本族 judgeSubstitution 全局处理(主流程最早执行)--不在此重复
  if (name === 'bash' || name === 'sh' || name === 'zsh' || name === 'dash') {
    // -c 判定覆盖组合短选项形态(-xc 含 c 即拦)与粘连形态(sh -c"ls" concatenation 节点 text 含 c,实测);
    // 长选项(-- 开头)不参与(--command 显式处理,其他 -- 开头不误拦)
    if (wordTexts(args).some((t) => isShellCFlag(t))) { // 词表统一去引号(引号 "-c" 可命中)
      hit(FORMS.codeInlineOption, name);
    }
    return;
  }
  const inlineOpt = wordTexts(args).some((t) => { // 词表统一去引号
    // --command 不在此列: shell 解释器的 --command 由上方 isShellCFlag 分支判定并 return,
    //   其余可至此的解释器(python/node/ruby/php/perl)无 --command 选项
    if (t.startsWith('--')) return t === '--eval' || t === '--print' || /^--(eval|print)=/.test(t);
    const flags = INLINE_OPT.get(name);
    if (flags === undefined) return false;
    // 组合短选项(-pe/-ne)含内联 flag 字母即拦; 豁免只限裸 -i 与点后缀粘连(-i.bak, 归原地修改族);
    //   原地后缀起始字母(SUFFIX_START, perl 的 i)之后的字母是备份后缀不判 flag(-pie 归原地修改)
    if (!t.startsWith('-') || t === '-i' || t.startsWith('-i.')) return false;
    let letters = t.slice(1);
    const stop = SUFFIX_START.get(name);
    if (stop !== undefined && letters.includes(stop)) letters = letters.slice(0, letters.indexOf(stop));
    return letters.split('').some((ch) => flags.includes(ch));
  });
  if (inlineOpt) {
    hit(FORMS.codeInline, name);
  }
}
// 命令替换 $()/反引号:语法树节点检测(任何命令,含双引号内嵌与嵌套--实测);
// 单引号 raw_string,注释 comment 天然不含此节点,零误拦
function judgeSubstitution(ctx) {
  if (ctx.hasSubstitution) {
    hit(FORMS.codeSubstitution);
  }
}
// 解释器从 heredoc 读取脚本(sh << EOF / <<EOF sh):脚本内容作为代码执行,内容不可审.
// cat << EOF(非解释器)放行.双形态判定:
//   形态一(后缀):容器内有 command(sh << EOF)→ unwrapExecHeredocName 处理执行器包装;
//   形态二(前缀):容器内无 command(<<EOF sh)→ heredoc_redirect 内第一个 word 是解释器
//   (实测树结构:heredoc_redirect(<<, heredoc_start, word, ...)).
function judgeHeredoc(ctx) {
  const { root } = ctx;
  const heredocs = descendantsOfType(root, 'heredoc_redirect');
  for (const hd of heredocs) {
    // heredoc_redirect 的父 redirected_statement
    let st = hd.parent;
    while (st !== null && st.type !== 'redirected_statement') st = st.parent;
    if (st === null) continue;
    const stCmds = descendantsOfType(st, 'command');
    let hdName = '';
    if (stCmds.length > 0) {
      // 后缀形态:单一来源 unwrapExecHeredocName 处理 EXEC_WRAPPERS 包装
      hdName = unwrapExecHeredocName(stCmds);
    } else {
      // 前缀形态(<<EOF sh):heredoc_redirect 内第一个 word 是解释器
      const hdWords = descendantsOfType(hd, 'word');
      if (hdWords.length > 0) hdName = textOf(hdWords[0]); // 经 textOf(契约: 族章判定文本不直读 .text)
    }
    hdName = baseName(hdName);
    if (INTERPRETERS.test(hdName)) {
      hit(FORMS.codeHeredoc);
      break;
    }
  }
}
// find/xargs 命令位的解释器判定经 dispatchInner 内层全族分派(与顶层同判据走 judgeCodeExec);
//   参数词不参与判定, 文件名含解释器字样不误拦.
// 降级表项见共享层降级表区域(本族表项 FALLBACK_CODE_EXEC 在彼处登记)

// ============ 族 15:APT 安装软件询问(region 15,refer_user) ============
// 防什么:apt 安装软件--占空间/改服务/依赖冲突/回退方式需用户裁决, 出现即转用户.
// 级别理由:refer_user=交还用户(环境可复用+可回退, 问用户最简单).
// 命中点:本族 judge 一处.无跨命令形态;无降级表项.
// 判定:不解析子命令(install/remove 等一律转用户); 仅 apt 进名单, pip/npm 等放行(虚拟机可复用).
//   region 15 协议值只增不改(既有 1-14 不动).
function judgeApt(ctx) {
  if (ctx.name === 'apt') {
    hit(FORMS.aptInstall);
  }
}

// ============ 命令分派表(命令名 → judge 数组;judge 按危险族组织) ============
// 一个命令可挂多个 judge(双挂形态:perl=-pi 原地修改+内联代码;
//   dd=按 of= 目标互斥命中 STORAGE 或 WRITE);数组内顺序=同 action 桶先命中序.
const COMMAND_RULES = new Map([
  ['git', [judgeGit, judgeEvidence]],                                // GIT 族破坏判定 + EVIDENCE 族 git log 条数(双挂, 按数组序执行)
  ['rm', [judgeDestroy]], ['unlink', [judgeDestroy]], ['truncate', [judgeDestroy]],
  ['find', [judgeDestroy]], ['xargs', [judgeDestroy]],                           // DESTROY 族
  ['mv', [judgeMvForce]],                                                        // MV_FORCE 族
  ['crontab', [judgeCrontabDel]],                                                // CRONTAB_DEL 族
  ['tee', [judgeWrite]], ['cat', [judgeWrite]], ['echo', [judgeWrite]],
  ['printf', [judgeWrite]], ['tr', [judgeWrite]], ['sort', [judgeWrite]],
  ['uniq', [judgeWrite]],                                                        // WRITE 族
  ['sed', [judgeEvidence]],                                                      // EVIDENCE 族(整命令物理禁用)
  ['dd', [judgeDdStorage, judgeDdWrite]],                                        // STORAGE+WRITE 双挂(of= 目标互斥)
  ['perl', [judgeWrite, judgeCodeExec]],                                         // WRITE+CODE_EXEC 双挂(-pi/-e)
  ['awk', [judgeEvidence]],                                                      // EVIDENCE 族(整命令物理禁用)
  ['head', [judgeEvidence]], ['tail', [judgeEvidence]], ['grep', [judgeEvidence]],
  ['rg', [judgeEvidence]], ['cut', [judgeEvidence]],                             // EVIDENCE 族
  ['eval', [judgeCodeExec]], ['bash', [judgeCodeExec]], ['sh', [judgeCodeExec]],
  ['zsh', [judgeCodeExec]], ['dash', [judgeCodeExec]], ['python', [judgeCodeExec]],
  ['python3', [judgeCodeExec]], ['node', [judgeCodeExec]], ['ruby', [judgeCodeExec]],
  ['php', [judgeCodeExec]], ['ksh', [judgeCodeExec]], ['ash', [judgeCodeExec]],
  ['busybox', [judgeCodeExec]],                                        // CODE_EXEC 族(词级直接拦)
  ['apt', [judgeApt]],                                                 // 安装询问(region 15)
]);
// 未登记命令默认分派:PRIV/REMOTE/SYSTEM/STORAGE/KILL/OVERWRITE 六族 judge.
// 数组顺序=六族判定序;各族按 name 互斥判定(命中其一后其余不命中).
const DEFAULT_JUDGES = [judgePriv, judgeRemote, judgeSystem, judgeStorage, judgeKill, judgeRsync];

// 内层命令位分派(单一来源, 消费点: dispatchDestroyInner 的 find/xargs 命令位): 内层命令走
//   COMMAND_RULES/DEFAULT_JUDGES 全族判定, 与顶层同判据(一致性原则 -- 顶层 reboot 拦而
//   find -exec reboot 放行的缺口由此消除), 不维护内层专属危险名单; ctx 是外层 ctx 的裁剪形态 --
//   redirs 恒空(内层无独立重定向上下文, 重定向归属由 redirsOf/judgeNestedWrite 按树形处理),
//   无 cmdText/root/allCmds 等树上下文(文案生成在 finalDecision 用外层 cmdText, judge 不消费
//   ctx.cmdText; 内层 judge 需要原始命令串时由调用方显式传参, 不走 ctx); 递归安全(find -exec find
//   形态) -- 命令位切片严格变短; sudo/doas 链内剥穿找真实命令判危险, 命令位链上的提权词同时
//   命中 privilege(与顶层 judgePriv 同语义, 归并后 refer_user 优先; 裁决依据: refer_user 判据
//   是授权, sudo 恒触发授权轴).
function dispatchInner(name, args) {
  const ctx = { name, args, redirs: [], root: null, allCmds: [], hasSubstitution: false, gitlogSeen: false };
  const judges = COMMAND_RULES.get(name) ?? DEFAULT_JUDGES;
  for (const j of judges) j(ctx);
}

// ============ 主流程 ============
// 降级表区域(表项定义/拼接序/设计理由)已集中于共享层, 此处直接消费 FALLBACK_TABLE.

// 匹配源协议:阶段一/二用语法树节点,阶段三用 root/allCmds,降级用 cmdText 原始串.
// 顺序执行(顺序有语义): 解析与阶段一/二/三共四段, finalDecision 为四段之后的出口裁决:
//   解析 → 阶段一(命令替换全局,hasSubstitution) → 阶段二(逐命令分派,name/base/args/redirs/gitlogSeen) → 阶段三(跨命令,root/allCmds) → finalDecision
function analyze(cmdText) {
  resetHits();
  // 预算默认值 200ms/50000 节点;环境变量口子仅供测试强制降级用例注入(ANALYZER_MAX_NODES=1
  // 确定性强制降级走降级分支--时间预算有竞争不用 TIMEOUT 注入,见测试脚本降级段注释);
  // 降级方向是宁拦勿放,注入只可能多拦不可能少拦,无绕过风险
  const r = parse(cmdText, { timeoutMs: Number(process.env.ANALYZER_TIMEOUT_MS) || ANALYZER_TIMEOUT_MS_DEFAULT, maxNodes: Number(process.env.ANALYZER_MAX_NODES) || ANALYZER_MAX_NODES_DEFAULT });
  if (!r.ok) {
    // ==== 解析降级(tree-sitter 预算耗尽/aborted)====
    // degraded 置位语义: 进入降级路径即置位(本分支与下方 hasError 补扫两处), allow 也如实带出 --
    //   字段报告"本次判定经过无法分析路径", 不以表项是否命中为条件(若以命中为条件, 未命中时
    //   放行会谎报正常解析);
    // 各族降级表项汇总于 FALLBACK_TABLE--新增降级形态只加所属族章的表项;
    // 与语法树路径互斥:r.ok 时走各章 judge 与 stage,此处只服务解析失败,宁拦勿放;
    // 与主表的语义对齐由测试脚本强制降级用例(ANALYZER_MAX_NODES=1 确定性注入)逐表项锁定
    fallbackDegraded = true;
    for (const [pred, act] of FALLBACK_TABLE) if (pred(cmdText)) act();
    return finalDecision(cmdText);
  }
  const root = r.rootNode;
  // hasError 降级树(畸形输入:未闭合引号/未完结构)--官方约定调用方按"无法分析"降级处理:
  // 正常判定照旧执行(残缺树仍可用),但末尾追加降级表补扫(补扫只填未占位的 action 桶,
  // 不可能少拦);畸形输入在 AI 会话实测常见
  const needFallbackScan = r.hasError === true;
  const hasSubstitution = descendantsOfType(root, 'command_substitution').length > 0;
  const allCmds = descendantsOfType(root, 'command');
  const pipelines = descendantsOfType(root, 'pipeline');
  const gitLogPipelineCmds = new Set();
  for (const pl of pipelines) {
    const plCmds = descendantsOfType(pl, 'command');
    const hasGitLog = plCmds.some((c) => isGitLogCmd(c));
    if (hasGitLog) {
      for (const c of plCmds) gitLogPipelineCmds.add(c);
    }
  }

  // 统一上下文(judge/stage 共用) -- 字段清单(dispatchInner 构造的内层 ctx 是本清单的裁剪形态,
  //   无 cmdText/root/allCmds, 见 dispatchInner 注释):
  //   name 命令名(经 commandNameOf/commandAt 归一) / args 参数节点数组(argsOf 产物) /
  //   redirs 写方向重定向目标数组(redirsOf 产物, textOf 去引号) / cmdText 原始命令串(文案生成在
  //   finalDecision 用它, judge 不消费) / root 语法树根(阶段三跨命令 stage 遍历用) /
  //   allCmds 全部 command 节点(组合筛选用) / hasSubstitution 是否含命令替换节点(阶段一) /
  //   gitlogSeen 同管道 git log 场景标记(EVIDENCE 阈值分档用).
  const ctx = { name: '', args: [], redirs: [], cmdText, root, allCmds, hasSubstitution, gitlogSeen: false };

  // ==== 阶段一:命令替换全局 ====
  // 最早执行:任何命令含 command_substitution 节点($()/反引号/双引号内嵌/嵌套)即 deny.
  // 在分派循环前拦截,保证 judgeCodeExec 无需重复检查命令替换.
  judgeSubstitution(ctx);

  // ==== 阶段二:逐命令分派 ====
  // 对语法树每个 command 节点:取命令名 → 执行器剥离(EXEC_WRAPPERS 包装取真实命令)→
  // basename 归一(/sbin/reboot → reboot)→ 查 COMMAND_RULES 分派表 → 逐个 judge(ctx).
  // 未登记命令走 DEFAULT_JUDGES(PRIV/REMOTE/SYSTEM/STORAGE/KILL/OVERWRITE 六族).
  for (const cmd of allCmds) {
    // 命令名经 commandNameOf 归一; 空串=空名或动态 -- 内容不可审, 命中 deny 后跳过分派
    let name = commandNameOf(cmd);
    if (name === '') {
      hit(FORMS.codeDynamicName);
      continue;
    }
    let args = argsOf(cmd);
    // command -v/-V 查询豁免(顶层): 查询不是执行, 放行不分派(链中形态由 commandAt 同判定)
    if (name === 'command' && isCommandQuery(wordTexts(args))) continue;
    // 执行器剥离: 链式包装经 commandAt 名单法一次剥穿; 剥不动驳回(命令位不可知, 宁拦勿放)
    if (EXEC_WRAPPERS.test(name)) {
      const at = commandAt(wordTexts(args), 0);
      if (at.name === '') {
        if (at.query) continue; // command -v/-V 查询豁免: 放行不分派
        hit(FORMS.peelFailed);
        continue;
      }
      name = at.name;
      args = args.slice(at.idx + 1);
    }
    const base = name; // name 已在上方经 commandNameOf 与 commandAt 归一(basename 并入其中), 不再重复归一
    // git log 场景标记:供 head/tail 用 50 阈值(仅同 pipeline 内 head/tail 有效,跨 pipeline 的 head -20 应回 300)
    const pipelineGitlog = gitLogPipelineCmds.has(cmd);

    // 统一按 basename 判定(/sbin/reboot → reboot)--judge 全部用 ctx.name 与命令名单比较
    ctx.name = base;
    ctx.args = args;
    ctx.redirs = redirsOf(cmd);
    ctx.gitlogSeen = pipelineGitlog;

    const judges = COMMAND_RULES.get(base) ?? DEFAULT_JUDGES;
    for (const j of judges) j(ctx);
  }

  // ==== 阶段三:跨命令判定 ====
  // 单命令内判定(阶段二)覆盖不到的组合形态,按顺序执行(顺序 = 数组顺序):
  //   裸重定向(OVERWRITE 族)→ 管道远程执行(PIPE_EXEC 族)→ 组合筛选(EVIDENCE 族)→
  //   heredoc 解释器(CODE_EXEC 族)→ 嵌套内写入(WRITE 族).
  judgeBareRedirect(ctx);
  judgePipelineExec(ctx);
  judgeFilterCombo(ctx);
  judgeHeredoc(ctx);
  judgeNestedWrite(ctx); // 嵌套内写入(WRITE 族跨命令形态)

  // ==== hasError 补扫:降级树判定后追加降级表扫描原始文本 ====
  // degraded 置位语义与解析降级分支一致: 补扫触发即置位(畸形树下的判定与放行都如实带 degraded)
  if (needFallbackScan) {
    fallbackDegraded = true;
    for (const [pred, act] of FALLBACK_TABLE) if (pred(cmdText)) act();
  }

  return finalDecision(cmdText);
}

// ============ 入口 ============
let input = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (chunk) => { input += chunk; });
process.stdin.on('end', () => {
  const decision = analyze(input);
  process.stdout.write(JSON.stringify(decision) + '\n');
});
