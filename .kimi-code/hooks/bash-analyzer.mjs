#!/usr/bin/env node
// bash 命令分析器（tree-sitter-bash 语法树 + 节点类型化规则）——01-bash-guard.sh 的判定层
// 输入：stdin 读入 command 字符串（原始 Bash 工具命令）
// 输出：stdout JSON {action, region, label, reason}（动作 ask/dead/backup/soft 之一）
//      或 {action:"allow"}
// 架构：
//   1. 常量区：阈值/名单/表（改阈值只改这里；阈值语义单一来源 isBelowThreshold；
//      表驱动三张：GIT_TABLE 子命令 / INLINE_OPT 解释器内联选项 /
//      FALLBACK_TABLE 解析降级形态——加形态 = 加表项，不改分支）
//   2. 树提取层：argsOf/commandNameOf/redirsOf/extractNums/isBelowThreshold/optionWordsBeforeDashDash——保留节点类型
//   3. 参数工具（单一来源）：wordTexts/joinedTexts（文本提取）/isDevNull（空设备豁免）/
//      isExecCandidate/findExecCandidateIndex/peelExecChain/unwrapExecFromPipeline/unwrapExecHeredocName
//      （执行器剥离族，链式剥到底）——judge 与 stage 复用，不再手写 filter+map/while+cand
//   4. 规则层：6 个 judge 函数，统一签名 judge(ctx)——按命令族内聚（阈值判定走 isBelowThreshold）
//   5. 分派表 COMMAND_RULES：命令名 → judge 数组（加命令族 = 加表项，不再改分派链；
//      一个命令可挂多个 judge，如 perl = [judgeWrite, judgeCodeExec]）
//   6. 跨命令阶段 STAGES：6 个 stage 函数，统一签名 stage(ctx)——命令替换/裸重定向/
//      管道远程/组合筛选/heredoc/参数位置解释器，顺序显式
//   7. 统一上下文 ctx = {name, base, args, redirs, cmdText, root, allCmds,
//      hasSubstitution, gitlogSeen}（匹配源协议见 analyze 阶段注释）
// region 编号语义见常量区 R 定义（跨进程协议字段：值不可变，编号混用处如实命名）
// 与旧版（576 行正则版 / 596 行 if/else 版）的差异（全部有当次实测支撑）：
//   1. 数字提取：number 节点 + 参数 word 精确前缀匹配（双路径）——head -5 的 -5 是
//      number 节点；file-5 的 -5 在 word 内部不误匹配
//   2. 命令替换检测：command_substitution 节点（覆盖 $()/反引号/双引号内嵌/嵌套），
//      单引号 raw_string、注释 comment 天然不含此节点，零误拦
//   3. 选项判定：-- 分隔符位置——-- 之后的 word 不是选项，路径内 -f 子串不构成选项
//   4. grep -v 判定：word 文本精确匹配——grep -v2 不误拦
// 保留：四桶收集 + 优先级 ask>dead>backup>soft、GIT_TABLE 表驱动、执行器剥离、
//       解析预算耗尽正则兜底（宁拦勿放）
// 依赖：同目录 tree-sitter-bash.mjs（官方 kimi-code 仓库 dist 拷贝，
//       来源 commit a23680e293155f10447626defaa45c8b55236a7e，hash fcf39bab...）

import { parse, descendantsOfType } from './tree-sitter-bash.mjs';

// ============ 常量 ============
const THRESHOLD_LINES = 300;      // head/tail 截断行数阈值（N<300 拦）
const THRESHOLD_GITLOG = 50;      // git log 条数阈值（N<50 拦，50 本数放行）
const EXEC_WRAPPERS = /^(command|exec|builtin|env|nohup|time|setsid|nice|timeout)$/; // 消费点：analyze主循环执行器剥离 + judgePipelineExec管道剥离 + judgeHeredoc后缀形态 + peelExecChain循环内（4处复用，单一来源）
const INTERPRETERS = /^(bash|sh|zsh|dash|python3?|node|perl|ruby|php)$/; // 消费点：judgePipelineExec管道 + judgeHeredoc + judgeParamInterpreter参数位置（3处复用，单一来源；judgeCodeExec内联经INLINE_OPT表驱动，新增解释器只加表项）
const FILTER_TOOLS = /^(grep|rg|cut|sed|awk|sort|uniq)$/; // 消费点：judgeFilterCombo组合筛选计数 + sort/uniq豁免分支（1处，单一来源）
// curl/wget 外发不拦截：搜索/查询是高频正当需求，拦截确认成本高于风险收益
// （本环境为虚拟机，无高价值个人数据，现实世界危险不在 hook 深化防护）。
// 边界：judgePipelineExec 仍拦 curl|sh 管道执行远程代码（dead 3，属任意代码执行族）；
// git push 仍拦 ask 10（仓库实体边界保护，与单文件外发不同族）。
const SYS_SUB = /^(reboot|poweroff|halt|suspend)$/;
const INLINE_OPT = new Map([ // 解释器→内联选项短前缀（单一来源，judgeCodeExec查表，新增解释器只加表项）
  ['python', '-c'], ['python3', '-c'], ['node', '-e'], ['perl', '-e'], ['ruby', '-e'], ['php', '-r'],
]); // 解释器内联执行（python -c / node -e / perl -e / ruby -e / php -r）一律拦死（内容不可审），
// 不再做特征判定——特征枚举不完，os.remove 等删除 API 可绕过
const GIT_TABLE = [ // 子命令;动作;触发正则（空=无条件）;豁免正则（命中=放行）——与旧版一致
  ['push', 'ask', /.*/, /.*--dry-run.*/],
  ['clean', 'dead', null, null],
  ['reset', 'backup', /.*(--hard|--soft|--mixed|HEAD).*/, /.*--abort.*/],
  ['rebase', 'backup', null, /.*--abort.*/],
  ['branch', 'backup', /.*(-D\b|-f\b|--force).*/, null],
  ['checkout', 'backup', /.*(-B\b|-f\b|--force| -- ).*/, null],
  ['restore', 'backup', null, null],
  ['tag', 'backup', /.*-d .*/, null],
  ['filter-branch', 'backup', null, null],
  ['rm', 'backup', null, null],
  ['pull', 'backup', null, null],
  ['update-ref', 'backup', /.*-d .*/, null],
  ['stash', 'backup', /.*(clear|drop).*/, null],
  ['worktree', 'backup', /.*remove.*/, null],
  ['gc', 'backup', null, null],
  ['prune', 'backup', null, null],
  ['reflog', 'backup', /.*(expire|delete).*/, null],
];
const WRITE_CMDS = /^(cat|echo|printf|awk|tr|sort|uniq)$/; // 段内含重定向即 soft 11 的名单（消费点：judgeWrite重定向写入，1处，单一来源）

// region 编号（跨进程协议字段：外壳按"区域N"写拦截日志、按 region=11 区分写入类——
// 值不可变，变即断拦截日志与文档的历史口径；编号混用处如实命名）
const R = {
  PRIV: 1,        // 提权（sudo/su/pkexec，ask）
  REMOTE: 2,      // 远程连接/传输（ssh/scp，ask）
  PIPE_EXEC: 3,   // 管道执行远程代码（curl|sh 管道，dead）
  SYSTEM: 4,      // 系统重启/关机/挂起（dead）
  CRONTAB_DEL: 5, // crontab -r 删除全部定时任务（dead）
  DESTROY: 6,     // 删除与清空（rm/find/xargs dead；truncate backup；降级 mkfs 族 dead）
  MV_FORCE: 7,    // mv -f 强制覆盖（dead）
  STORAGE: 8,     // 存储设备操作（mkfs/parted/fdisk/dd of=/dev/，dead）
  KILL: 9,        // 进程终止（kill -9/pkill/killall，dead）
  GIT: 10,        // git（push ask / clean dead / 其余 backup）
  WRITE: 11,      // 写入未用 Edit/Write（soft）
  OVERWRITE: 12,  // 裸重定向清空与 rsync --delete（backup）
  EVIDENCE: 13,   // 证据截断/筛选（soft）
  CODE_EXEC: 14,  // 任意代码执行（dead）
};

const FALLBACK_TABLE = [ // 解析降级同源表（与 COMMAND_RULES/WRITE_CMDS 结构同构，新增死形态只加表项；与主表语义对齐靠测试强制降级用例锁定）
  [(t) => /rm(\s|$)/.test(t), () => hit('dead', R.DESTROY, '直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）', '彻底不可逆')],
  [(t) => /(^|\s)(eval|bash|sh|zsh|dash)\s+(-c|--command)/.test(t), () => hit('dead', R.CODE_EXEC, '解释器内联执行（代码内容不可审）', '任意代码执行')],
  [(t) => /\$\(/.test(t), () => hit('dead', R.CODE_EXEC, '命令替换 $(...)（动态构造命令，用户不可审）', '任意代码执行')],
  [(t) => /(^|\s)(reboot|shutdown|poweroff|halt|kexec|suspend)(\s|$)/.test(t), () => hit('dead', R.SYSTEM, '系统重启/关机/挂起', '彻底不可逆')],
  [(t) => /(^|\s)(mkfs(\.|\s|$)|fdisk(\s|$)|parted(\s|$))/.test(t), () => hit('dead', R.STORAGE, '存储设备操作（mkfs（含 mkfs.ext4 等点后缀）/fdisk/parted，解析降级兜底）', '彻底不可逆')],
  [(t) => /(^|\s)truncate(\s|$)/.test(t), () => hit('dead', R.DESTROY, '清空文件（truncate，解析降级兜底严于主表 backup）', '彻底不可逆')],
  [(t) => /(^|\s)((kill|pkill|killall)(\s|$))/.test(t), () => hit('dead', R.KILL, '进程终止（kill/pkill/killall，解析降级兜底）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+push(\s|$)/.test(t), () => hit('ask', R.GIT, '向远端推送（git push）', '超出 AI 授权')],
];

// ============ 命中收集（四桶 + 优先级 ask>dead>backup>soft） ============
const hits = { ask: null, dead: null, backup: null, soft: null };
const PRIORITY = ['ask', 'dead', 'backup', 'soft'];
function resetHits() {
  hits.ask = null; hits.dead = null; hits.backup = null; hits.soft = null;
}
function hit(action, region, label, reason) {
  if (hits[action] === null) hits[action] = { region, label, reason };
}
function finalDecision() {
  for (const a of PRIORITY) {
    if (hits[a] !== null) return { action: a, ...hits[a] };
  }
  return { action: 'allow' };
}

// ============ 树提取层（保留节点类型，不压平成纯文本） ============
// 参数节点类型：word / number / string / raw_string / concatenation / expansion / variable_assignment
function argsOf(cmdNode) {
  const out = [];
  for (const c of cmdNode.children) {
    if (c.type === 'command_name') continue;
    if (c.type === 'file_redirect' || c.type === 'heredoc_redirect') continue;
    if (!c.isNamed) continue; // 匿名节点（; & 等标点）不参与判定
    out.push({ type: c.type, text: c.text });
  }
  return out;
}

// 命令名：command_name 的第一个 word 后代；绝对路径取 basename
function commandNameOf(cmdNode) {
  const names = descendantsOfType(cmdNode, 'command_name');
  if (names.length === 0) return '';
  const words = descendantsOfType(names[0], 'word');
  if (words.length === 0) return '';
  return words[0].text;
}
function baseName(name) {
  const slash = name.lastIndexOf('/');
  return slash >= 0 ? name.slice(slash + 1) : name;
}

// 该命令关联的重定向目标（file_redirect 的最后一个 word 文本）
function redirsOf(cmdNode, root) {
  const redirs = [];
  // 形态一：redirected_statement(command, file_redirect) 后缀
  for (const st of descendantsOfType(root, 'redirected_statement')) {
    const stCmds = descendantsOfType(st, 'command');
    if (!stCmds.includes(cmdNode)) continue;
    for (const fd of descendantsOfType(st, 'file_redirect')) {
      const words = descendantsOfType(fd, 'word');
      if (words.length > 0) redirs.push(words[words.length - 1].text);
    }
  }
  // 形态二：command 内前缀重定向（> a cmd x）
  for (const c of cmdNode.children) {
    if (c.type !== 'file_redirect') continue;
    const words = descendantsOfType(c, 'word');
    if (words.length > 0) redirs.push(words[words.length - 1].text);
  }
  return redirs;
}

// ============ 参数工具（单一来源：数字/选项提取只在此定义） ============
// 数字提取（双路径）：
//   路径 A：number 节点（head -5 → number<-5>、head -n 5 → number<5>）
//   路径 B：word 精确前缀匹配（head -n300 → word<-n300>、grep -m5 → word<-m5>、
//            --max-count=5 / --lines=5 等号粘连）
// 注意：只在该命令自己的参数范围内匹配；file-5 的 word 前缀不匹配任何选项模式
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

// 选项判定：-- 之前的 word 且以 - 开头（- 与 -- 本身除外）是选项
function optionWordsBeforeDashDash(args) {
  const out = [];
  for (const a of args) {
    if (a.type !== 'word') continue;
    if (a.text === '--') break;
    if (a.text.startsWith('-') && a.text !== '-') out.push(a.text);
  }
  return out;
}
function wordTexts(args) { // word 文本提取单一来源（新增调用只用此函数，不再手写 filter+map）
  const out = [];
  for (const a of args) if (a.type === 'word') out.push(a.text);
  return out;
}
function joinedTexts(args) { // 拼接文本单一来源（新增调用只用此函数，不再手写 map+join）
  return args.map((a) => a.text).join(' ');
}
function isDevNull(t) { // 空设备豁免单一来源（新增形态只改此函数，WRITE两处共用）
  return t === '/dev/null' || /^\/dev\/null[0-9]*$/.test(t);
}

function isExecCandidate(a) {
  if (a.type === 'variable_assignment' || a.type === 'number') return false;
  return !a.text.startsWith('-') && !/^\d+[smhd]?$/.test(a.text) && !/^[A-Za-z_][A-Za-z0-9_]*=/.test(a.text);
}
function findExecCandidateIndex(args) {
  for (let i = 0; i < args.length; i++) if (isExecCandidate(args[i])) return i;
  return -1;
}
function peelExecChain(name, args) {
  let curName = name;
  let curArgs = args;
  while (EXEC_WRAPPERS.test(curName)) {
    const idx = findExecCandidateIndex(curArgs);
    if (idx < 0) break;
    curName = baseName(curArgs[idx].text);
    curArgs = curArgs.slice(idx + 1);
  }
  return { name: curName, args: curArgs };
}
function unwrapExecFromPipeline(plNames, plCmds, idx) {
  let dst = plNames[idx];
  let k = idx;
  while (k < plNames.length && EXEC_WRAPPERS.test(dst)) {
    const wArgs = argsOf(plCmds[k]);
    const peeled = peelExecChain(dst, wArgs);
    if (peeled.name !== dst) { dst = peeled.name; break; }
    k++; dst = plNames[k];
  }
  return dst;
}
function unwrapExecHeredocName(stCmds) {
  const hdName = commandNameOf(stCmds[0]);
  if (!EXEC_WRAPPERS.test(hdName)) return hdName;
  const hdArgs = argsOf(stCmds[0]);
  const peeled = peelExecChain(hdName, hdArgs);
  return peeled.name;
}

// 阈值判定（单一来源：300/50 语义只在此定义，judgeGit 与 judgeEvidence 三分支共 4 处复用不重写）
// gitlogSeen=true 时 head/tail 用 50 阈值（git log | head 60 放行），否则用 300
function isBelowThreshold(nums, gitlogSeen) {
  if (nums.length === 0) return { truncated: true, threshold: gitlogSeen ? THRESHOLD_GITLOG : THRESHOLD_LINES };
  for (const n of nums) {
    if (gitlogSeen && n >= THRESHOLD_GITLOG) continue;
    if (n < THRESHOLD_LINES) return { truncated: true, hit: n, threshold: gitlogSeen ? THRESHOLD_GITLOG : THRESHOLD_LINES };
  }
  return { truncated: false };
}

// ============ 规则层（统一签名 judge(ctx)，ctx 见 analyze） ============

// git：表驱动 + log 条数
function judgeGit(ctx) {
  const { args } = ctx;
  const gsub = gitSubcmd(args);
  if (gsub === 'none') return;
  const joined = joinedTexts(args);
  for (const [sub, act, trig, exempt] of GIT_TABLE) {
    if (sub !== gsub) continue;
    if (trig === null || trig.test(joined)) {
      if (exempt !== null && exempt.test(joined)) return;
      if (act === 'ask') hit('ask', R.GIT, '向远端推送（git push，仓库与上游为单向 pull-only 关系）', '超出 AI 授权');
      else if (act === 'dead') hit('dead', R.GIT, '删除未跟踪文件（git clean，不可逆；AI 删文件请用 gio trash）', '彻底不可逆');
      else hit('backup', R.GIT, `git ${gsub}（可逆破坏，备份后放行）`, '可逆破坏待备份');
      return;
    }
  }
  if (gsub === 'log') {
    const nums = extractNums(args);
    const r = isBelowThreshold(nums, true);
    if (r.truncated && nums.length > 0) hit('soft', R.EVIDENCE, `git log 自带条数限制（少于 ${r.threshold} 条，与 head 阈值一致）`, '证据截断');
  }
}
function gitSubcmd(args) {
  // 跳过赋值前缀（variable_assignment 节点，LANG=C git log）与选项值
  let i = 0;
  while (i < args.length) {
    const a = args[i];
    if (a.type === 'variable_assignment') { i += 1; continue; }
    const t = a.text;
    if (t === '-C' || t === '-c' || t === '--exec-path') { i += 2; continue; }
    if (t.startsWith('-')) { i += 1; continue; }
    return t;
  }
  return 'none';
}

// 删除类：rm/unlink 无条件 dead；find/xargs/mv/crontab 参数判定；truncate backup
function judgeDelete(ctx) {
  const { name, args } = ctx;
  if (name === 'rm' || name === 'unlink') {
    hit('dead', R.DESTROY, `直接删除（${name}，不可逆；删文件请用 gio trash 丢回收站）`, '彻底不可逆');
    return;
  }
  if (name === 'truncate') {
    hit('backup', R.DESTROY, '清空文件（truncate，内容可备份恢复；清空日志等正当用途）', '可逆破坏待备份');
    return;
  }
  if (name === 'find') {
    const words = wordTexts(args);
    if (words.includes('-delete')) {
      hit('dead', R.DESTROY, '批量删除（find -delete）', '彻底不可逆');
      return;
    }
    for (let i = 0; i < words.length; i++) {
      if (words[i] === '-exec' && words[i + 1] === 'rm') {
        hit('dead', R.DESTROY, '批量删除（find -exec rm）', '彻底不可逆');
        return;
      }
    }
    return;
  }
  if (name === 'xargs') {
    if (args.some((a) => a.type === 'word' && a.text === 'rm')) {
      hit('dead', R.DESTROY, '批量删除（xargs rm 管道批量）', '彻底不可逆');
    }
    return;
  }
  if (name === 'mv') {
    // 仅 -- 之前的 word 是选项；路径内 -f 子串（b-f）不构成选项（实测 tree 结构）
    const opts = optionWordsBeforeDashDash(args);
    if (opts.some((t) => t === '-f' || t === '--force' || /^-[bintuv]*f[bintuv]*$/.test(t))) {
      hit('dead', R.MV_FORCE, '强制覆盖移动（mv -f 及组合形态如 -nf，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）', '彻底不可逆');
    }
    return;
  }
  if (name === 'crontab') {
    const words = wordTexts(args);
    if (words.includes('-r') || words.includes('-ir')) {
      hit('dead', R.CRONTAB_DEL, '删除全部定时任务（crontab -r/-ir——含仓库每 6 小时自动备份任务，不可逆且无备份；-l/-e 放行）', '彻底不可逆');
    }
  }
}

// 写入强制：重定向/原地修改 → Edit/Write；awk 物理禁用；dd 分级（写入语义单一：有重定向/原地修改即 soft 11）
function judgeWrite(ctx) {
  const { name, args, redirs } = ctx;
  if (name === 'tee') {
    hit('soft', R.WRITE, 'tee 写文件（命令名即写入；写文件请用 Edit/Write）', '写入未用 Edit/Write');
    return;
  }
  if (name === 'awk') {
    hit('soft', R.EVIDENCE, 'awk 已物理禁用（head/tail 被拦后用 awk 可实现同款截断，禁止名单列不完，故整命令拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）', '证据截断');
    return;
  }
  // 重定向写入（名单 WRITE_CMDS，单一来源；匹配源为语法树 redirsOf，已区分前缀/后缀两形态）
  if (WRITE_CMDS.test(name)) {
    for (const t of redirs) {
      if (isDevNull(t)) continue; // /dev/null 非文件写入
      hit('soft', R.WRITE, `${name} 重定向写入（写文件请用 Edit/Write）`, '写入未用 Edit/Write');
      break;
    }
    return;
  }
  if (name === 'sed') {
    const words = wordTexts(args);
    // -i 判定：以 -i 开头的 word 都是原地修改形态（-i / -i.bak 后缀 / -in=-i+-n 组合）
    if (words.some((t) => t.startsWith('-i'))) {
      hit('soft', R.WRITE, 'sed -i 原地修改', '写入未用 Edit/Write');
    } else if (words.includes('-n')) {
      hit('soft', R.EVIDENCE, 'sed -n 已物理禁用（与 awk 同因：head/tail 被拦后实现同款截断）；读文件用 Read 工具（行号锚定、可分段）、提取用 grep -E 正向匹配', '证据截断');
    }
    return;
  }
  if (name === 'perl') {
    const words = wordTexts(args);
    if (words.includes('-pi') || words.some((t) => t.startsWith('-pi'))) {
      hit('soft', R.WRITE, 'perl -pi 原地修改', '写入未用 Edit/Write');
    }
    return;
  }
  if (name === 'dd') {
    const words = wordTexts(args);
    for (let i = 0; i < words.length; i++) {
      const w = words[i];
      let target = '';
      if (w.startsWith('of=')) {
        target = w.slice(3).trim();
        // of= 空格形态（of= /dev/sda）：of= 后跟独立 word 是目标
        if (target === '' && i + 1 < words.length) target = words[i + 1];
      } else {
        continue;
      }
      if (isDevNull(target)) continue; // /dev/null 豁免（与重定向写入分支同一 isDevNull）
      if (/^\/dev\/(sd|hd|nvme|mmcblk|vd)[0-9]*/.test(target)) {
        hit('dead', R.STORAGE, '向块设备写入（dd of=/dev/，能毁备份盘本身）', '彻底不可逆');
      } else {
        hit('soft', R.WRITE, 'dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）', '写入未用 Edit/Write');
      }
      break;
    }
  }
}

// 证据纪律（防偷懒核心）：截断/筛选/组合（阈值语义走 isBelowThreshold 单一来源）
function judgeEvidence(ctx) {
  const { name, args, gitlogSeen } = ctx;
  if (name === 'head' || name === 'tail') {
    const words = wordTexts(args);
    if (words.some((t) => t.startsWith('-c'))) {
      hit('soft', R.EVIDENCE, `${name} -c 字节截断`, '证据截断');
      return;
    }
    const nums = extractNums(args);
    if (name === 'tail' && words.includes('-f')) {
      // tail -f 持续跟踪非截断（带数字参数参与阈值）
      if (nums.length === 0) return;
      const r = isBelowThreshold([nums[0]], gitlogSeen);
      if (r.truncated) hit('soft', R.EVIDENCE, `tail -f -n ${nums[0]} 截断（少于 ${r.threshold} 行）`, '证据截断');
      return;
    }
    if (nums.length === 0) {
      hit('soft', R.EVIDENCE, `${name} 无数字参数截断或跳读形态（${name} +N 从第 N 行起跳读）`, '证据截断');
      return;
    }
    const r = isBelowThreshold(nums, gitlogSeen);
    if (r.truncated) hit('soft', R.EVIDENCE, `${name} -${r.hit} 截断（少于 ${r.threshold} 行）`, '证据截断');
    return;
  }
  if (name === 'grep' || name === 'rg') {
    const words = wordTexts(args);
    // -v/--invert-match：word 精确匹配（grep -v2 的 -v2 不匹配，实测 tree 结构）
    if (words.includes('--invert-match') || words.some((t) => /^-[a-zA-Z]*v[a-zA-Z]*$/.test(t))) {
      hit('soft', R.EVIDENCE, 'grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）', '证据筛选');
    }
    const nums = extractNums(args);
    const r = isBelowThreshold(nums, false);
    if (r.truncated && nums.length > 0) hit('soft', R.EVIDENCE, `grep/rg -m 匹配数截断（少于 ${r.threshold}）`, '证据筛选');
    return;
  }
  if (name === 'cut') {
    const words = wordTexts(args);
    // -c 粘连形态（cut -c1-5）也拦——与 head -c 判定统一
    if (words.some((t) => t.startsWith('-c'))) {
      hit('soft', R.EVIDENCE, 'cut -c 字符截断（与 head -c 字节截断同类）', '证据截断');
    }
  }
}

// 任意代码执行：eval/命令替换/解释器内联/heredoc/管道/参数位置
function judgeCodeExec(ctx) {
  const { name, args } = ctx;
  if (name === 'eval') {
    hit('dead', R.CODE_EXEC, 'eval 执行任意字符串（内容不可审，用户无法验证）', '任意代码执行');
    return;
  }
  // 命令替换由阶段一 judgeSubstitution 全局处理（主流程最早执行）——不在此重复
  if (name === 'bash' || name === 'sh' || name === 'zsh' || name === 'dash') {
    // -c 支持粘连形态（sh -c"ls"、sh -c"rm -rf /"——concatenation 节点 text 以 -c 开头，实测）；
    // 长选项（-- 开头）不参与 -c 前缀匹配（--command 显式处理，其他 -- 开头不误拦）
    if (args.some((a) => a.text === '--command' || (a.text.startsWith('-c') && !a.text.startsWith('--')))) {
      hit('dead', R.CODE_EXEC, `解释器内联执行（${name} -c，代码内容不可审；脚本文件 ${name} script.sh 放行）`, '任意代码执行');
    }
    return;
  }
  // 解释器内联（python -c / node -e / perl -e / ruby -e / php -r）：
  // 代码内容不可审——不分析内容（特征枚举永远不完，os.remove/os.system/fs.unlinkSync 等
  // 删除与执行 API 可绕过命令级拦截），一律拦死（至少先拒绝）。
  // 写文件有正规渠道 Edit/Write（hook 强制），不需要解释器内联写文件通道。
  // 按语言区分内联选项：
  //   - ruby -r 是 require（加载库）不是内联执行——只拦 -e
  //   - node --eval 等价 -e（内联）——必须拦
  //   - 长选项（-- 开头）不参与 -e/-c/-r 短选项前缀匹配（--expose-gc 等正常选项不误拦）
  const inlineOpt = args.some((a) => {
    const t = a.text;
    if (t.startsWith('--')) return t === '--eval' || t === '--command'; // 长选项只有显式内联
    const pref = INLINE_OPT.get(name);
    if (pref === undefined) return false;
    return t === pref || t.startsWith(pref);
  });
  if (inlineOpt) {
    hit('dead', R.CODE_EXEC, `解释器内联执行（${name} 内联代码，内容不可审；写文件请用 Edit/Write 工具，脚本文件形态（${name} 脚本文件）放行）`, '任意代码执行');
  }
}

// 辅助区：提权/远程/外发/系统状态/存储/进程
function judgeAux(ctx) {
  const { name, args, cmdText } = ctx;
  if (name === 'sudo' || name === 'su' || name === 'pkexec') {
    hit('ask', R.PRIV, `提权操作（${name}，AI 会话没有密码无法完成）`, '超出 AI 授权');
    return;
  }
  if (name === 'ssh' || name === 'scp') {
    hit('ask', R.REMOTE, `远程连接/传输（${name}，AI 会话无远程凭据，需用户配合执行）`, '超出 AI 授权');
    return;
  }
  // curl/wget 外发不拦截（见常量区注释）；curl|sh 管道执行由 judgePipelineExec 拦 dead 3
  if (name === 'reboot' || name === 'shutdown' || name === 'poweroff' || name === 'halt' || name === 'kexec' || name === 'suspend') {
    hit('dead', R.SYSTEM, `系统重启/关机/挂起（${name}）`, '彻底不可逆');
    return;
  }
  if (name === 'init' && /(^|\s|\/)init\s+[06](\s|$)/.test(cmdText)) {
    hit('dead', R.SYSTEM, '系统重启/关机（init 6/0）', '彻底不可逆');
    return;
  }
  if (name === 'systemctl') {
    const words = wordTexts(args);
    if (words.some((w) => SYS_SUB.test(w))) {
      hit('dead', R.SYSTEM, '系统重启/关机/挂起（systemctl 子命令）', '彻底不可逆');
    }
    return;
  }
  if (/^mkfs/.test(name)) {
    hit('dead', R.STORAGE, '格式化（mkfs，能毁备份盘本身）', '彻底不可逆');
    return;
  }
  if (name === 'parted' || name === 'fdisk') {
    const words = wordTexts(args);
    if (!(words.includes('-l') || words.includes('--list'))) {
      hit('dead', R.STORAGE, `分区操作（${name}，能毁备份盘本身；查看分区信息请用 lsblk）`, '彻底不可逆');
    }
    return;
  }
  if (name === 'kill') {
    const joined = joinedTexts(args);
    if (/(-9\b|-KILL\b|-SIGKILL\b|-s[ =]\s*(9|KILL|SIGKILL)\b|--signal\s*[= ]\s*(9|KILL|SIGKILL)\b)/.test(joined)) {
      hit('dead', R.KILL, '强制杀进程（kill 信号 9/KILL，影响运行态，备份无法恢复）', '彻底不可逆');
    }
    return;
  }
  if (name === 'pkill' || name === 'killall') {
    hit('dead', R.KILL, `强制杀进程（${name} 影响运行态，备份无法恢复）`, '彻底不可逆');
    return;
  }
  if (name === 'rsync') {
    const joined = joinedTexts(args);
    if (!/--dry-run/.test(joined) && /--delete/.test(joined)) {
      hit('backup', R.OVERWRITE, 'rsync --delete', '可逆破坏待备份');
    }
    return;
  }
  // 注：裸重定向（: > file）由跨命令阶段 judgeBareRedirect 统一处理——
  // 本函数不判裸重定向（redirected_statement 无 command 的形态走阶段三）
}

// ============ 命令分派表（命令名 → judge 数组；未登记默认 [judgeAux]） ============
const COMMAND_RULES = new Map([
  ['git', [judgeGit]],
  ['rm', [judgeDelete]], ['unlink', [judgeDelete]], ['truncate', [judgeDelete]],
  ['find', [judgeDelete]], ['xargs', [judgeDelete]], ['mv', [judgeDelete]], ['crontab', [judgeDelete]],
  ['tee', [judgeWrite]], ['sed', [judgeWrite]], ['awk', [judgeWrite]], ['dd', [judgeWrite]],
  ['cat', [judgeWrite]], ['echo', [judgeWrite]], ['printf', [judgeWrite]],
  ['tr', [judgeWrite]], ['sort', [judgeWrite]], ['uniq', [judgeWrite]],
  ['perl', [judgeWrite, judgeCodeExec]],   // 双挂：原地修改（-pi）+ 内联代码（-e）
  ['head', [judgeEvidence]], ['tail', [judgeEvidence]], ['grep', [judgeEvidence]],
  ['rg', [judgeEvidence]], ['cut', [judgeEvidence]],
  ['eval', [judgeCodeExec]], ['bash', [judgeCodeExec]], ['sh', [judgeCodeExec]],
  ['zsh', [judgeCodeExec]], ['dash', [judgeCodeExec]], ['python', [judgeCodeExec]],
  ['python3', [judgeCodeExec]], ['node', [judgeCodeExec]], ['ruby', [judgeCodeExec]],
  ['php', [judgeCodeExec]],
]);

// ============ 跨命令阶段（统一签名 stage(ctx)，顺序 = 数组顺序） ============

// 命令替换 $()/反引号：语法树节点检测（任何命令，含双引号内嵌与嵌套——实测）
function judgeSubstitution(ctx) {
  if (ctx.hasSubstitution) {
    hit('dead', R.CODE_EXEC, '命令替换 $(...) 或反引号（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）', '任意代码执行');
  }
}

// 裸重定向（段首 > file / : > file）：redirected_statement 无 command 且含 file_redirect
// 排除 heredoc 前缀（<<EOF cat：输入重定向非清空）
function judgeBareRedirect(ctx) {
  const { root } = ctx;
  for (const st of descendantsOfType(root, 'redirected_statement')) {
    const stCmds = descendantsOfType(st, 'command');
    if (stCmds.length === 0) {
      if (descendantsOfType(st, 'heredoc_redirect').length > 0) continue;
      hit('backup', R.OVERWRITE, '裸重定向清空（段首 > file 及无空格形态 >file）', '可逆破坏待备份');
      break;
    }
    const stName = commandNameOf(stCmds[0]);
    if (stName === ':') {
      hit('backup', R.OVERWRITE, '裸重定向清空（: > file 及无空格形态 :>file）', '可逆破坏待备份');
      break;
    }
  }
}

// ==== 管道远程执行（curl/wget 输出交给解释器） ====
// 目的：网络下载工具（curl/wget）的输出若直接交给解释器（sh/bash/python 等）执行，
//       等于执行未知远程代码——无条件 dead。
// 实现：
//   1. 遍历语法树全部 pipeline 节点；
//   2. 对每个 pipeline 取命令名序列 plNames（含执行器剥离后的真实名）；
//   3. 找 curl/wget 位置 i，向后扫 j（i 之后的每个命令）；
//   4. 若 j 处是执行器包装（EXEC_WRAPPERS：timeout/command/env 等），从它的参数中
//      取第一个非选项非数字参数作为候选命令名（timeout 5 sh → sh），继续向后；
//   5. 候选名命中 INTERPRETERS（sh/bash/python 等）→ dead。
// 三重循环是语义必需：外层 pipeline、中层 curl 定位、内层执行器剥离链。
function judgePipelineExec(ctx) {
  const { root } = ctx;
  const pipelines = descendantsOfType(root, 'pipeline');
  for (const pl of pipelines) {
    const plCmds = descendantsOfType(pl, 'command');
    const plNames = plCmds.map(commandNameOf).map(baseName);
    for (let i = 0; i < plNames.length; i++) {
      if (plNames[i] === 'curl' || plNames[i] === 'wget') {
        for (let j = i + 1; j < plNames.length; j++) {
          const dst = unwrapExecFromPipeline(plNames, plCmds, j);
          if (INTERPRETERS.test(dst)) {
            hit('dead', R.PIPE_EXEC, '管道执行远程代码（网络下载工具 curl/wget 的输出直接交给解释器执行未知代码）', '彻底不可逆');
            break;
          }
        }
      }
    }
  }
}

// 组合筛选（≥2 筛选工具且含非 sort/uniq）——整个命令串计数；已有 soft 命中则不重复判
function judgeFilterCombo(ctx) {
  if (hits.soft !== null) return;
  const { allCmds } = ctx;
  let filterTools = 0;
  let sortuniqOnly = true;
  for (const cmd of allCmds) {
    const n = baseName(commandNameOf(cmd));
    if (FILTER_TOOLS.test(n)) {
      filterTools++;
      if (!/^(sort|uniq)$/.test(n)) sortuniqOnly = false;
    }
  }
  if (filterTools >= 2 && !sortuniqOnly) {
    hit('soft', R.EVIDENCE, `复杂组合筛选（${filterTools} 个筛选工具组合）——筛选面过小/过于复杂`, '证据筛选');
  }
}

// ==== 解释器从 heredoc 读取脚本 ====
// 目的：解释器从 heredoc 读取内容执行（sh << EOF / <<EOF sh），脚本内容作为代码
//       执行、内容不可审——dead。cat << EOF（非解释器）放行。
// 实现（双形态判定）：
//   1. 遍历语法树全部 heredoc_redirect 节点；
//   2. 向上找父 redirected_statement（含该 heredoc 的命令容器）；
//   3. 形态一（后缀）：容器内有 command（如 sh << EOF）→ 取 command 名；
//      若该命令是执行器包装（EXEC_WRAPPERS）→ 从参数取候选解释器名（timeout 5 sh 形态）；
//   4. 形态二（前缀）：容器内无 command（如 <<EOF sh）→ heredoc_redirect 内
//      第一个 word 是解释器（实测树结构：heredoc_redirect(<<, heredoc_start, word, ...)）；
//   5. 候选名命中 INTERPRETERS → dead。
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
      // 后缀形态：单一来源 unwrapExecHeredocName 处理 EXEC_WRAPPERS 包装
      hdName = unwrapExecHeredocName(stCmds);
    } else {
      // 前缀形态（<<EOF sh）：heredoc_redirect 内第一个 word 是解释器
      // （实测：redirected_statement(heredoc_redirect(<<, heredoc_start, word, ...))）
      const hdWords = descendantsOfType(hd, 'word');
      if (hdWords.length > 0) hdName = hdWords[0].text;
    }
    hdName = baseName(hdName);
    if (INTERPRETERS.test(hdName)) {
      hit('dead', R.CODE_EXEC, `解释器从 heredoc 读取脚本（${hdName} << EOF，脚本内容作为代码执行，内容不可审）`, '任意代码执行');
      break;
    }
  }
}

// 参数位置解释器 -c（find -exec sh -c 等）——word 形态参数才判定
function judgeParamInterpreter(ctx) {
  const { allCmds } = ctx;
  for (const cmd of allCmds) {
    const n = commandNameOf(cmd);
    if (n === 'find' || n === 'xargs' || n === 'env' || n === 'nice' || n === 'timeout' || n === 'nohup') {
      const words = wordTexts(argsOf(cmd));
      for (let i = 0; i < words.length; i++) {
        if (INTERPRETERS.test(words[i]) && (words[i + 1] === '-c' || words[i + 1] === '--command')) {
          hit('dead', R.CODE_EXEC, '解释器内联执行（参数位置解释器 -c，代码内容不可审）', '任意代码执行');
          break;
        }
      }
    }
  }
}

// ============ 主流程（匹配源协议：阶段一/二用语法树节点，阶段三用 root/allCmds，降级用 cmdText 原始串） ============
// 四段顺序执行（顺序有语义）：
//   解析 → 阶段一（命令替换全局，hasSubstitution） → 阶段二（逐命令分派，name/base/args/redirs/gitlogSeen） → 阶段三（跨命令，root/allCmds） → finalDecision
function analyze(cmdText) {
  resetHits();
  // 预算默认值 200ms/50000 节点；环境变量口子仅供测试强制降级用例注入（ANALYZER_TIMEOUT_MS=1
  // 强制解析超时走降级分支）——降级方向是宁拦勿放，注入只可能多拦不可能少拦，无绕过风险
  const r = parse(cmdText, { timeoutMs: Number(process.env.ANALYZER_TIMEOUT_MS) || 200, maxNodes: Number(process.env.ANALYZER_MAX_NODES) || 50000 });
  if (!r.ok) {
    // ==== 解析降级（tree-sitter 预算耗尽/aborted）====
    // 同源表驱动：新增死形态只加 FALLBACK_TABLE 表项，不改分支（结构同 COMMAND_RULES）
    // 语义与语法树路径互斥：r.ok 时走六 judge 加六 stage，此处只服务解析失败，宁拦勿放
    // 与主表的语义对齐由测试脚本强制降级用例（ANALYZER_TIMEOUT_MS=1）逐表项锁定
    for (const [pred, act] of FALLBACK_TABLE) if (pred(cmdText)) act();
    return finalDecision();
  }
  const root = r.rootNode;
  const hasSubstitution = descendantsOfType(root, 'command_substitution').length > 0;
  const allCmds = descendantsOfType(root, 'command');
  const pipelines = descendantsOfType(root, 'pipeline');
  const gitLogPipelineCmds = new Set();
  for (const pl of pipelines) {
    const plCmds = descendantsOfType(pl, 'command');
    const hasGitLog = plCmds.some((c) => {
      const n = baseName(commandNameOf(c));
      if (n !== 'git') return false;
      return gitSubcmd(argsOf(c)) === 'log';
    });
    if (hasGitLog) {
      for (const c of plCmds) gitLogPipelineCmds.add(c);
    }
  }

  // 统一上下文（judge/stage 共用）
  const ctx = { name: '', base: '', args: [], redirs: [], cmdText, root, allCmds, hasSubstitution, gitlogSeen: false };

  // ==== 阶段一：命令替换全局 ====
  // 最早执行：任何命令含 command_substitution 节点（$()/反引号/双引号内嵌/嵌套）即 dead。
  // 在分派循环前拦截，保证 judgeCodeExec 无需重复检查命令替换。
  judgeSubstitution(ctx);

  // ==== 阶段二：逐命令分派 ====
  // 对语法树每个 command 节点：取命令名 → 执行器剥离（EXEC_WRAPPERS 包装取真实命令）→
  // basename 归一（/sbin/reboot → reboot）→ 查 COMMAND_RULES 分派表 → 逐个 judge(ctx)。
  // 未登记命令默认 [judgeAux]（提权/远程/系统状态等辅助规则）。
  for (const cmd of allCmds) {
    let name = commandNameOf(cmd);
    let args = argsOf(cmd);
    // 执行器剥离：链式包装（timeout 5 env sh → 逐级剥至 sh，单一来源 peelExecChain）
    if (EXEC_WRAPPERS.test(name)) {
      const peeled = peelExecChain(name, args);
      name = peeled.name;
      args = peeled.args;
    }
    const base = baseName(name);
    // git log 场景标记：供 head/tail 用 50 阈值（仅同 pipeline 内 head/tail 有效，跨 pipeline 的 head -20 应回 300）
    const pipelineGitlog = gitLogPipelineCmds.has(cmd);

    // 统一按 basename 判定（/sbin/reboot → reboot）——judge 全部用 ctx.name 与命令名单比较
    ctx.name = base;
    ctx.base = base;
    ctx.args = args;
    ctx.redirs = redirsOf(cmd, root);
    ctx.gitlogSeen = pipelineGitlog;

    const judges = COMMAND_RULES.get(base) ?? [judgeAux];
    for (const j of judges) j(ctx);
  }

  // ==== 阶段三：跨命令判定 ====
  // 单命令内判定（阶段二）覆盖不到的组合形态，按顺序执行（顺序 = 数组顺序，与旧版一致）：
  //   裸重定向（> file 清空）→ 管道远程执行（curl|sh）→ 组合筛选（grep|grep）→
  //   heredoc 解释器（sh << EOF）→ 参数位置解释器（find -exec sh -c）。
  judgeBareRedirect(ctx);
  judgePipelineExec(ctx);
  judgeFilterCombo(ctx);
  judgeHeredoc(ctx);
  judgeParamInterpreter(ctx);

  return finalDecision();
}

// ============ 入口 ============
let input = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (chunk) => { input += chunk; });
process.stdin.on('end', () => {
  const decision = analyze(input);
  process.stdout.write(JSON.stringify(decision) + '\n');
});
