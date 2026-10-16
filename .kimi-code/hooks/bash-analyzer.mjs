#!/usr/bin/env node
// bash 命令分析器（tree-sitter-bash 语法树 + 危险族轴心规则）——01-bash-guard.sh 的判定层
// 输入：stdin 读入 command 字符串（原始 Bash 工具命令）
// 输出：stdout JSON {action, region, label, reason}（action 为 ask/dead/backup/soft 之一）或 {action:"allow"}
// 组织结构：危险族轴心——14 个危险族各一章（按 region 数字序），每族集中该族全部判定：
//   命令形态（judge 函数）+ 跨命令形态（stage 函数）+ 解析降级表项（fallback 常量）。
//   一族危险在哪里判：只看一族章。共享机制（命中收集/树提取/参数工具/执行器剥离）在共享层。
// 拦截级别语义：ask=交还用户（AI 会话无权执行）；dead=备份也解除不了（彻底不可逆）；
//   backup=备份能解除（外壳做 300 秒新鲜备份校验后放行）；soft=证据纪律（截断/筛选/写入强制）。
// region 数字是跨进程协议字段：外壳按"区域N"写拦截日志、按 region=11 区分写入类——
//   值不可变，变即断拦截日志与文档的历史口径；编号混用处如实命名（见 R 定义注释）。
// 依赖：同目录 tree-sitter-bash.mjs（官方解析器 dist 拷贝——来源/同步状态/行为契约见同目录 AGENTS.md）。
// 解析行为（官方契约）：永不抛错；预算耗尽返回 {ok:false} 走各族降级表项（宁拦勿放）。

import { parse, descendantsOfType } from './tree-sitter-bash.mjs';

// ============ 共享层：region 协议常量 ============
const R = {
  PRIV: 1,        // 提权（sudo/su/pkexec，ask）
  REMOTE: 2,      // 远程连接/传输（ssh/scp，ask）
  PIPE_EXEC: 3,   // 管道执行远程代码（curl|sh 管道，dead）
  SYSTEM: 4,      // 系统重启/关机/挂起（dead）
  CRONTAB_DEL: 5, // crontab -r 删除全部定时任务（dead）
  DESTROY: 6,     // 删除与清空（rm/find/xargs，dead）
  DESTROY_TRUNCATE: 6, // truncate 清空专用细分名（主表 backup/降级 dead——值同为 6，协议不变，细分名标语义对象）
  MV_FORCE: 7,    // mv -f 强制覆盖（dead）
  STORAGE: 8,     // 存储设备操作（mkfs/parted/fdisk/dd of=/dev/，dead）
  KILL: 9,        // 进程终止（kill -9/pkill/killall，dead）
  GIT: 10,        // git 通用（表驱动 backup 主名与降级拦死项）
  GIT_PUSH: 10,   // git push 专用细分名（ask——值同为 10，协议不变）
  GIT_CLEAN: 10,  // git clean 专用细分名（dead——值同为 10，协议不变）
  WRITE: 11,      // 写入未用 Edit/Write（soft）
  OVERWRITE: 12,  // 裸重定向清空与 rsync --delete（backup）
  EVIDENCE: 13,   // 证据截断/筛选（soft）
  CODE_EXEC: 14,  // 任意代码执行（dead）
};

// ============ 共享层：命中收集（四桶 + 优先级 ask>dead>backup>soft） ============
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

// ============ 共享层：树提取（保留节点类型，不压平成纯文本） ============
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
// 形态一从命令节点上溯父 redirected_statement（parent 链，与 judgeHeredoc 同款上溯）——
// 管道/命令替换内的命令上溯同样落到外层容器（与全局反查语义一致）
function redirsOf(cmdNode) {
  const redirs = [];
  // 形态一：redirected_statement(command, file_redirect) 后缀
  let st = cmdNode.parent;
  while (st !== null && st.type !== 'redirected_statement') st = st.parent;
  if (st !== null) {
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

// ============ 共享层：参数工具（文本/数字/选项提取单一来源） ============
function wordTexts(args) { // word 文本提取单一来源（新增调用只用此函数，不再手写 filter+map）
  const out = [];
  for (const a of args) if (a.type === 'word') out.push(a.text);
  return out;
}
function joinedTexts(args) { // 拼接文本单一来源（新增调用只用此函数，不再手写 map+join）
  return args.map((a) => a.text).join(' ');
}
function isDevNull(t) { // 空设备豁免单一来源（新增形态只改此函数；消费点：WRITE 族重定向/dd 文件分支 + STORAGE 族 dd 块设备分支，4 处共用）
  return t === '/dev/null' || /^\/dev\/null[0-9]*$/.test(t);
}

// sed 脚本提取:第一个非选项参数是脚本;-e 的值也是脚本(-f 是脚本文件,内容可 Read 审,不提取)。
// 参数取全部文本节点(word/string/raw_string/concatenation)——引号脚本是 string/raw_string,
// 不是 word;脚本文本剥首尾配对引号后再做动作检测。
function sedScripts(args) {
  const out = [];
  const strip = (t) => {
    const q = t[0];
    if ((q === "'" || q === '"') && t.length >= 2 && t[t.length - 1] === q) return t.slice(1, -1);
    return t;
  };
  for (let i = 0; i < args.length; i++) {
    const t = args[i].text;
    if (t === '-e') { if (i + 1 < args.length) out.push(strip(args[i + 1].text)); i += 1; continue; }
    if (t.startsWith('-')) continue;
    out.push(strip(t));
    break;
  }
  return out;
}
// sed 脚本动作识别(窄形态:动作锚定段首/分号/大括号后,s/y 命令内部一般不误伤)。
//   d 删行、q 提前退出、w 写文件(独立 w 动作形态)。地址段宽松匹配(/re/ 正则地址含字母)。
// 已知边界:$q 输出全量不截断同拦(等价 cat 的无用形态,零实际损失);
//   s 替换命令尾部的 w file flag 形态(s/a/b/w f)不覆盖;s 替换文本含 w 空格 词 且构成本命令
//   结尾形态时误伤(罕见);非法脚本(如 s/a/b/d)误拦(sed 本身报错,零实际损失)。
function sedScriptHits(script) {
  return {
    d: /(^|[;{])\s*[^;{}]*?d\s*([;}]|$)/.test(script),
    q: /(^|[;{])\s*[^;{}]*?q\s*([;}]|$)/.test(script),
    w: /(^|[;{])\s*[^;{}]*?w\s+\S+\s*([;}]|$)/.test(script),
  };
}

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

// 阈值判定（单一来源：300/50 语义只在此定义，GIT 族与 EVIDENCE 族共 4 处复用不重写）
const THRESHOLD_LINES = 300;      // head/tail 截断行数阈值（N<300 拦）
const THRESHOLD_GITLOG = 50;      // git log 条数阈值（N<50 拦，50 本数放行）
// gitlogSeen=true 时 head/tail 用 50 阈值（git log | head 60 放行），否则用 300
function isBelowThreshold(nums, gitlogSeen) {
  if (nums.length === 0) return { truncated: true, threshold: gitlogSeen ? THRESHOLD_GITLOG : THRESHOLD_LINES };
  for (const n of nums) {
    if (gitlogSeen && n >= THRESHOLD_GITLOG) continue;
    if (n < THRESHOLD_LINES) return { truncated: true, hit: n, threshold: gitlogSeen ? THRESHOLD_GITLOG : THRESHOLD_LINES };
  }
  return { truncated: false };
}

// ============ 共享层：执行器剥离（timeout 5 env sh → 逐级剥至 sh） ============
// EXEC_WRAPPERS 消费点：analyze 主循环分派前剥离 + PIPE_EXEC 族管道剥离 +
//   CODE_EXEC 族 heredoc 后缀形态 + peelExecChain 循环内（4 处复用，单一来源）
const EXEC_WRAPPERS = /^(command|exec|builtin|env|nohup|time|setsid|nice|timeout)$/;
// INTERPRETERS 消费点：PIPE_EXEC 族管道判定 + CODE_EXEC 族 heredoc/参数位置（3 处复用，单一来源；
//   CODE_EXEC 族命令级内联经 INLINE_OPT 表驱动，新增解释器只加表项）
const INTERPRETERS = /^(bash|sh|zsh|dash|python3?|node|perl|ruby|php)$/;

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
function unwrapExecHeredocName(stCmds) {
  const hdName = commandNameOf(stCmds[0]);
  if (!EXEC_WRAPPERS.test(hdName)) return hdName;
  const hdArgs = argsOf(stCmds[0]);
  const peeled = peelExecChain(hdName, hdArgs);
  return peeled.name;
}

// ============ 族 1：PRIV 提权（region 1，ask） ============
// 防什么：sudo/su/pkexec 提权——AI 会话没有密码无法完成，执行即越权。
// 级别理由：ask=交还用户（非不可逆，是 AI 无权执行；用户本人可执行）。
// 命中点：本族 judge 一处。无跨命令形态；无降级表项。
function judgePriv(ctx) {
  const { name } = ctx;
  if (name === 'sudo' || name === 'su' || name === 'pkexec') {
    hit('ask', R.PRIV, `提权操作（${name}，AI 会话没有密码无法完成）`, '超出 AI 授权');
    return;
  }
}

// ============ 族 2：REMOTE 远程（region 2，ask） ============
// 防什么：ssh/scp 远程连接与传输——AI 会话无远程凭据，需用户配合执行。
// 级别理由：ask=交还用户。curl/wget 外发不拦截（用户裁决：搜索/查询是高频正当需求，
//   拦截确认成本高于风险收益；本环境为虚拟机，无高价值个人数据，现实世界危险不在 hook 深化防护）。
// 命中点：本族 judge 一处。无跨命令形态；无降级表项。
function judgeRemote(ctx) {
  const { name } = ctx;
  if (name === 'ssh' || name === 'scp') {
    hit('ask', R.REMOTE, `远程连接/传输（${name}，AI 会话无远程凭据，需用户配合执行）`, '超出 AI 授权');
    return;
  }
}

// ============ 族 3：PIPE_EXEC 管道执行远程代码（region 3，dead） ============
// 防什么：网络下载工具（curl/wget）的输出直接交给解释器（sh/bash/python 等）执行——
//   等于执行未知远程代码。
// 级别理由：dead=备份也解除不了（远程代码执行的副作用不可回滚）。
// 命中点：本族 stage 一处（judgePipelineExec）。无命令形态 judge（curl/wget 单命令放行，
//   见 REMOTE 族注）；降级表项 FALLBACK_PIPE_EXEC（双谓词：直接管道解释器 / 经单级执行器；
//   更深包装降级不覆盖，已知面）。
// 实现：
//   1. 遍历语法树全部 pipeline 节点；
//   2. 对每个 pipeline 取命令名序列 plNames；
//   3. 找 curl/wget 位置 i，向后逐位置扫 j——j 循环是唯一前进职责；
//   4. j 处是执行器包装则剥一层链（peelExecChain 链式剥到底；剥不动保持原名不命中）；
//   5. 命中 INTERPRETERS → dead。
function judgePipelineExec(ctx) {
  const { root } = ctx;
  const pipelines = descendantsOfType(root, 'pipeline');
  for (const pl of pipelines) {
    const plCmds = descendantsOfType(pl, 'command');
    const plNames = plCmds.map(commandNameOf).map(baseName);
    for (let i = 0; i < plNames.length; i++) {
      if (plNames[i] === 'curl' || plNames[i] === 'wget') {
        for (let j = i + 1; j < plNames.length; j++) {
          let dst = plNames[j];
          if (EXEC_WRAPPERS.test(dst)) dst = peelExecChain(dst, argsOf(plCmds[j])).name;
          if (INTERPRETERS.test(dst)) {
            hit('dead', R.PIPE_EXEC, '管道执行远程代码（网络下载工具 curl/wget 的输出直接交给解释器执行未知代码）', '彻底不可逆');
            break;
          }
        }
      }
    }
  }
}

const FALLBACK_PIPE_EXEC = [
  // 双谓词：管道后直接跟解释器 / 经单级执行器（timeout/env 等）后跟解释器。
  // 精度边界：grep/sed 的参数含解释器名不命中（名单外工具不抵管道位）；多级包装不覆盖。
  [(t) => /\b(curl|wget)\b[^|]*\|\s*(bash|sh|zsh|dash|python3?|node|perl|ruby|php)(\s|$)/.test(t)
      || /\b(curl|wget)\b[^|]*\|\s*(timeout|env|command|exec|nice|nohup|time|setsid|builtin)\s+[^|]*\b(bash|sh|zsh|dash|python3?|node|perl|ruby|php)\b/.test(t),
    () => hit('dead', R.PIPE_EXEC, '管道执行远程代码（curl/wget 输出交解释器，解析降级备用）', '彻底不可逆')],
];

// ============ 族 4：SYSTEM 系统重启/关机/挂起（region 4，dead） ============
// 防什么：reboot/shutdown/poweroff/halt/kexec/suspend、init 6/0、systemctl 子命令——
//   影响整机运行态。
// 级别理由：dead=备份也解除不了（运行态破坏备份无法恢复）。
// 命中点：本族 judge 一处（judgeSystem）。无跨命令形态；降级表项 FALLBACK_SYSTEM。
const SYS_SUB = /^(reboot|poweroff|halt|suspend)$/;
function judgeSystem(ctx) {
  const { name, args } = ctx;
  if (name === 'reboot' || name === 'shutdown' || name === 'poweroff' || name === 'halt' || name === 'kexec' || name === 'suspend') {
    hit('dead', R.SYSTEM, `系统重启/关机/挂起（${name}）`, '彻底不可逆');
    return;
  }
  // init 0/6 判定用本命令 args（不用 cmdText 全文——复合命令参数值含 "init 6" 字样不误拦）；
  // 数字参数是 number 节点（非 word），判定两种类型都看
  if (name === 'init') {
    const has06 = args.some((a) => (a.type === 'word' || a.type === 'number') && (a.text === '0' || a.text === '6'));
    if (has06) {
      hit('dead', R.SYSTEM, '系统重启/关机（init 6/0）', '彻底不可逆');
    }
    return;
  }
  if (name === 'systemctl') {
    const words = wordTexts(args);
    if (words.some((w) => SYS_SUB.test(w))) {
      hit('dead', R.SYSTEM, '系统重启/关机/挂起（systemctl 子命令）', '彻底不可逆');
    }
    return;
  }
}
const FALLBACK_SYSTEM = [
  [(t) => /(^|\s)(reboot|shutdown|poweroff|halt|kexec|suspend)(\s|$)/.test(t), () => hit('dead', R.SYSTEM, '系统重启/关机/挂起', '彻底不可逆')],
];

// ============ 族 5：CRONTAB_DEL 删除全部定时任务（region 5，dead） ============
// 防什么：crontab -r/-ir——删除全部定时任务（含仓库每 6 小时自动备份任务）。
// 级别理由：dead=备份也解除不了（crontab 配置不在仓库备份范围内——backup-repo.sh 只备仓库目录）。
// 命中点：本族 judge 一处。无跨命令形态；无降级表项。
function judgeCrontabDel(ctx) {
  const { name, args } = ctx;
  if (name === 'crontab') {
    const words = wordTexts(args);
    if (words.includes('-r') || words.includes('-ir')) {
      hit('dead', R.CRONTAB_DEL, '删除全部定时任务（crontab -r/-ir——含仓库每 6 小时自动备份任务，不可逆且无备份；-l/-e 放行）', '彻底不可逆');
    }
  }
}

// ============ 族 6：DESTROY 删除与清空（region 6，dead/backup） ============
// 防什么：rm/unlink 直接删除、find -delete/-exec rm/-execdir rm、xargs rm 批量删除、truncate 清空文件。
// 级别理由：rm 族 dead——hook 无法验证目标路径是否在备份范围内（仓外路径备份解除不了），
//   宁拦勿放统一拦死，且 gio trash 提供更优替代；truncate backup——仓内清日志等正当用途存在，
//   备份能解除（降级路径无备份校验能力，降级表项拦死）。
// 命中点：本族 judge 一处（judgeDestroy）。无跨命令形态；降级表项 FALLBACK_DESTROY_RM/TRUNCATE。
function judgeDestroy(ctx) {
  const { name, args } = ctx;
  if (name === 'rm' || name === 'unlink') {
    hit('dead', R.DESTROY, `直接删除（${name}，不可逆；删文件请用 gio trash 丢回收站）`, '彻底不可逆');
    return;
  }
  if (name === 'truncate') {
    hit('backup', R.DESTROY_TRUNCATE, '清空文件（truncate，内容可备份恢复；清空日志等正当用途）', '可逆破坏待备份');
    return;
  }
  if (name === 'find') {
    const words = wordTexts(args);
    if (words.includes('-delete')) {
      hit('dead', R.DESTROY, '批量删除（find -delete）', '彻底不可逆');
      return;
    }
    for (let i = 0; i < words.length; i++) {
      if ((words[i] === '-exec' || words[i] === '-execdir') && words[i + 1] !== undefined && baseName(words[i + 1]) === 'rm') {
        hit('dead', R.DESTROY, '批量删除（find -exec rm / -execdir rm，含绝对路径形态）', '彻底不可逆');
        return;
      }
    }
    return;
  }
  if (name === 'xargs') {
    if (args.some((a) => a.type === 'word' && baseName(a.text) === 'rm')) {
      hit('dead', R.DESTROY, '批量删除（xargs rm 管道批量，含绝对路径形态）', '彻底不可逆');
    }
    return;
  }
}
const FALLBACK_DESTROY_RM = [
  [(t) => /rm(\s|$)/.test(t), () => hit('dead', R.DESTROY, '直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）', '彻底不可逆')],
];
const FALLBACK_DESTROY_TRUNCATE = [
  [(t) => /(^|\s)truncate(\s|$)/.test(t), () => hit('dead', R.DESTROY_TRUNCATE, '清空文件（truncate，解析降级备用拦死——严于主表 backup：降级无备份校验能力）', '彻底不可逆')],
];

// ============ 族 7：MV_FORCE mv 移动/覆盖（region 7，backup） ============
// 防什么：不带 -n 的 mv（含 -f/--force/裸 mv）对已存在目标静默覆盖——实测默认 mv 即覆盖，
//   静态判定看不到目标是否存在，含纯重命名在内统一按覆盖风险对待。
// 级别理由：backup=备份能解除（300 秒新鲜备份后可执行；mv -n 是无损替代，直接放行）。
// 命中点：本族 judge 一处。无跨命令形态；降级表项 FALLBACK_MV（backup 类降级拦死）。
function judgeMvForce(ctx) {
  const { name, args } = ctx;
  if (name === 'mv') {
    // 仅 -- 之前的 word 是选项；路径内 -f 子串（b-f）不构成选项（实测 tree 结构）
    const opts = optionWordsBeforeDashDash(args);
    if (opts.some((t) => t === '-n' || t === '--no-clobber' || /^-[a-zA-Z]*n[a-zA-Z]*$/.test(t))) return;
    hit('backup', R.MV_FORCE, 'mv 移动/覆盖（不带 -n 的 mv 对已存在目标静默覆盖，含纯重命名；移动/重命名请用 mv -n 直接放行，或先备份再执行）', '可逆破坏待备份');
    return;
  }
}

// ============ 族 8：STORAGE 存储设备操作（region 8，dead） ============
// 防什么：mkfs 格式化、parted/fdisk 分区操作、dd of=/dev/ 块设备写——直接毁存储设备，
//   能毁备份盘本身。
// 级别理由：dead=备份也解除不了（毁的是备份的载体）。
// 命中点：本族 judge 两处（judgeStorage 名单形态 + judgeDdStorage 的 dd 块设备分支——
//   dd 按 of= 目标落两族：块设备归本族、普通文件归 WRITE 族，分派表双挂）。
// 无跨命令形态；降级表项 FALLBACK_STORAGE。
function judgeStorage(ctx) {
  const { name, args } = ctx;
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
}
function judgeDdStorage(ctx) {
  const { name, args } = ctx;
  if (name !== 'dd') return;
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
    if (isDevNull(target)) continue; // /dev/null 豁免（与 WRITE 族同一 isDevNull）
    if (/^\/dev\/(sd|hd|nvme|mmcblk|vd)[0-9]*/.test(target)) {
      hit('dead', R.STORAGE, '向块设备写入（dd of=/dev/，能毁备份盘本身）', '彻底不可逆');
    }
    break;
  }
}
const FALLBACK_STORAGE = [
  [(t) => /(^|\s)(mkfs(\.|\s|$)|fdisk(\s|$)|parted(\s|$))/.test(t), () => hit('dead', R.STORAGE, '存储设备操作（mkfs（含 mkfs.ext4 等点后缀）/fdisk/parted，解析降级备用）', '彻底不可逆')],
];

// ============ 族 9：KILL 进程终止（region 9，dead） ============
// 防什么：kill 信号 9/KILL、pkill/killall——强制终止进程，影响运行态。
// 级别理由：dead=备份也解除不了（运行态破坏备份无法恢复）。
// 命中点：本族 judge 一处。无跨命令形态；降级表项 FALLBACK_KILL。
// 判定模型：逐参数 text 判定（不用拼接全文子串——与 GIT 族同原则，参数值不参与判定）。
//   -9 是 number 节点（不在 wordTexts 输出），判定遍历全部参数；
//   kill 信号三形态（bash 内建 help 实测）：-s 信号名 / -n 信号编号 / -信号说明符直接形态，
//   另含 --signal 长选项与粘连/等号形态（-sKILL / -n9 / --signal=KILL）。
const KILL_SIGS = ['9', 'KILL', 'SIGKILL'];
function judgeKill(ctx) {
  const { name, args } = ctx;
  if (name === 'kill') {
    let found = false;
    for (let i = 0; i < args.length; i++) {
      const t = args[i].text;
      if (t === '-9' || t === '-KILL' || t === '-SIGKILL') { found = true; break; }
      if ((t === '-s' || t === '-n' || t === '--signal') && i + 1 < args.length && KILL_SIGS.includes(args[i + 1].text)) { found = true; break; }
      const m = t.match(/^(-s|-n|--signal)=?(.+)$/);
      if (m && KILL_SIGS.includes(m[2])) { found = true; break; }
    }
    if (found) {
      hit('dead', R.KILL, '强制杀进程（kill 信号 9/KILL，影响运行态，备份无法恢复）', '彻底不可逆');
    }
    return;
  }
  if (name === 'pkill' || name === 'killall') {
    hit('dead', R.KILL, `强制杀进程（${name} 影响运行态，备份无法恢复）`, '彻底不可逆');
    return;
  }
}
const FALLBACK_KILL = [
  [(t) => /(^|\s)((kill|pkill|killall)(\s|$))/.test(t), () => hit('dead', R.KILL, '进程终止（kill/pkill/killall，解析降级备用）', '彻底不可逆')],
];

// ============ 族 10：GIT（region 10，push ask / clean dead / 其余 backup） ============
// 防什么：git push（发布远端不可逆、仓库实体边界）、git clean（删未跟踪文件）、
//   reset/rebase/branch -D 等可逆破坏族。
// 级别理由：push ask=交还用户（仓库与上游单向 pull-only，发布由用户决定）；
//   clean dead——未跟踪文件不在 git 历史，删了备份才能救但 AI 会话无正当 clean 场景；
//   其余 backup=备份能解除（300 秒新鲜备份校验后放行）。
// 命中点：本族 judge 一处（judgeGit 表驱动）+ git log 条数判定（命中 EVIDENCE region——
//   与 gitSubcmd 耦合留本族，EVIDENCE 族注有指针）。
// 降级表项 FALLBACK_GIT。gitlogSeen 生产函数 isGitLogCmd 在本族（主流程调用）。
// 判定模型：逐参数 word 精确/前缀匹配（不用拼接全文子串——参数值（ref 名、提交信息、
//   文件名）含选项子串不参与判定，消除拼接子串的假豁免/假触发）。
// gitSubcmd 带值全局选项跳过表：-C/-c/--exec-path/--git-dir/--work-tree/--namespace
//   分离形态连值跳过；等号粘连形态（--git-dir=x）是单 word 走选项分支跳过。
const hasGitWord = (words, ...ws) => ws.some((w) => words.includes(w));
const hasGitWordPrefix = (words, p) => words.some((w) => w.startsWith(p));
const GIT_TABLE = [ // 子命令;动作;触发谓词（null=无条件）;豁免谓词（命中=放行）
  ['push', 'ask', null, (w) => hasGitWord(w, '--dry-run')],
  ['clean', 'dead', null, null],
  ['reset', 'backup', (w) => hasGitWord(w, '--hard', '--soft', '--mixed') || hasGitWordPrefix(w, 'HEAD'), (w) => hasGitWord(w, '--abort')],
  ['rebase', 'backup', null, (w) => hasGitWord(w, '--abort')],
  ['branch', 'backup', (w) => hasGitWord(w, '-D', '-f', '--force'), null],
  ['checkout', 'backup', (w) => hasGitWord(w, '-B', '-f', '--force') || hasGitWord(w, '--') || w.some((x) => x === '.' || x.startsWith('./') || x.startsWith('../') || x.startsWith('/')), null],
  ['restore', 'backup', null, null],
  ['tag', 'backup', (w) => hasGitWord(w, '-d'), null],
  ['filter-branch', 'backup', null, null],
  ['rm', 'backup', null, null],
  ['pull', 'backup', null, null],
  ['update-ref', 'backup', (w) => hasGitWord(w, '-d'), null],
  ['stash', 'backup', (w) => hasGitWord(w, 'clear', 'drop'), null],
  ['worktree', 'backup', (w) => hasGitWord(w, 'remove'), null],
  ['gc', 'backup', null, null],
  ['prune', 'backup', null, null],
  ['reflog', 'backup', (w) => hasGitWord(w, 'expire', 'delete'), null],
];
function judgeGit(ctx) {
  const { args } = ctx;
  const gsub = gitSubcmd(args);
  if (gsub === 'none') return;
  const words = wordTexts(args);
  for (const [sub, act, trig, exempt] of GIT_TABLE) {
    if (sub !== gsub) continue;
    if (trig === null || trig(words)) {
      if (exempt !== null && exempt(words)) return;
      if (act === 'ask') hit('ask', R.GIT_PUSH, '向远端推送（git push，仓库与上游为单向 pull-only 关系）', '超出 AI 授权');
      else if (act === 'dead') hit('dead', R.GIT_CLEAN, '删除未跟踪文件（git clean，不可逆；AI 删文件请用 gio trash）', '彻底不可逆');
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
  // 跳过赋值前缀（variable_assignment 节点，LANG=C git log）与带值全局选项
  // （分离形态连值一起跳过；等号粘连形态 --git-dir=x 是单 word 走选项分支跳过）
  let i = 0;
  while (i < args.length) {
    const a = args[i];
    if (a.type === 'variable_assignment') { i += 1; continue; }
    const t = a.text;
    if (t === '-C' || t === '-c' || t === '--exec-path' || t === '--git-dir' || t === '--work-tree' || t === '--namespace') { i += 2; continue; }
    if (t.startsWith('-')) { i += 1; continue; }
    return t;
  }
  return 'none';
}
// git log 管道场景识别（主流程调用，产出 gitlogSeen——EVIDENCE 族 head/tail 据此用 50 阈值）
function isGitLogCmd(cmd) {
  const n = baseName(commandNameOf(cmd));
  if (n !== 'git') return false;
  return gitSubcmd(argsOf(cmd)) === 'log';
}
const FALLBACK_MV = [
  [(t) => /(^|\s)mv(\s|$)/.test(t), () => hit('dead', R.MV_FORCE, 'mv 移动/覆盖（解析降级备用拦死——严于主表 backup：降级无备份校验能力，含 -n 形态同拦）', '彻底不可逆')],
];
const FALLBACK_GIT = [
  [(t) => /(^|\s)git\s+push(\s|$)/.test(t), () => hit('ask', R.GIT_PUSH, '向远端推送（git push）', '超出 AI 授权')],
  [(t) => /(^|\s)git\s+clean(\s|$)/.test(t), () => hit('dead', R.GIT_CLEAN, '删除未跟踪文件（git clean，解析降级备用）', '彻底不可逆')],
  // backup 类降级拦死（降级路径无备份校验能力，宁拦勿放——严于主表 backup，与 truncate 同原则）；
  // 带参数谓词与主表 GIT_TABLE 触发条件对齐（branch/tag 等只在带强制/删除参数时拦）
  [(t) => /(^|\s)git\s+reset\s+(\S*HEAD\S*|--hard|--soft|--mixed)/.test(t), () => hit('dead', R.GIT, 'git reset 重置到提交（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+checkout\s+[^|]*\s(\.|\S*[/.]\S*)(\s|$)/.test(t), () => hit('dead', R.GIT, 'git checkout 路径形态（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+(rebase|filter-branch|pull|gc|prune|restore|rm)(\s|$)/.test(t), () => hit('dead', R.GIT, 'git 可逆破坏子命令（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+(branch|tag|update-ref)\s+\S*(-[a-zA-Z]*[Df]|-d|--force)(\s|$)/.test(t), () => hit('dead', R.GIT, 'git 强制/删除子命令（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+checkout\s+(-[a-zA-Z]*[Bf][a-zA-Z]*|--force|--)(\s|$)/.test(t), () => hit('dead', R.GIT, 'git checkout 强制/恢复（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+stash\s+(clear|drop)(\s|$)/.test(t), () => hit('dead', R.GIT, 'git stash 清空/删除（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+worktree\s+remove(\s|$)/.test(t), () => hit('dead', R.GIT, 'git worktree 删除（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|\s)git\s+reflog\s+(expire|delete)(\s|$)/.test(t), () => hit('dead', R.GIT, 'git reflog 过期/删除（解析降级备用拦死）', '彻底不可逆')],
];

// ============ 族 11：WRITE 写入强制（region 11，soft） ============
// 防什么：tee 写文件、重定向写入、sed -i/perl -pi 原地修改、dd of= 写普通文件——
//   绕过 Edit/Write 工具的写入验证（写错位置静默失败）。
// 级别理由：soft=证据纪律（写入必须走有前后缀验证的 Edit/Write）。
// 命中点：本族 judge 两处（judgeWrite 名单形态 + judgeDdWrite 的 dd 文件分支——
//   dd 按 of= 目标落两族：普通文件归本族、块设备归 STORAGE 族，分派表双挂）。
// 无跨命令形态；无降级表项。
const WRITE_CMDS = /^(cat|echo|printf|awk|tr|sort|uniq)$/; // 段内含重定向即 soft 11 的名单（消费点：本族重定向写入，1处，单一来源）
function judgeWrite(ctx) {
  const { name, args, redirs } = ctx;
  if (name === 'tee') {
    // /dev/null 豁免：目标全是空设备且无写文件重定向时是纯透传，零写入；
    // 其余形态（写文件/追加/多目标/无参数加重定向写文件）拦
    const words = wordTexts(args);
    const files = words.filter((t) => !t.startsWith('-'));
    const redirWrites = redirs.filter((t) => !isDevNull(t));
    if ((files.length === 0 || files.every((t) => isDevNull(t))) && redirWrites.length === 0) return;
    hit('soft', R.WRITE, 'tee 写文件（命令名即写入；写文件请用 Edit/Write）', '写入未用 Edit/Write');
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
    // -i 判定：以 -i 开头的 word 都是原地修改形态（-i / -i.bak 后缀 / -in=-i+-n 组合）；
    // sed -n 证据截断判定归 EVIDENCE 族（分派表双挂，本族先判）
    if (words.some((t) => t.startsWith('-i')) || words.some((t) => t === '--in-place' || t.startsWith('--in-place='))) {
      hit('soft', R.WRITE, 'sed 原地修改（-i / --in-place）', '写入未用 Edit/Write');
      return;
    }
    for (const sc of sedScripts(args)) {
      if (sedScriptHits(sc).w) {
        hit('soft', R.WRITE, 'sed w 动作写文件（实测覆盖写，截断目标旧内容；写文件请用 Edit/Write）', '写入未用 Edit/Write');
        return;
      }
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
}
function judgeDdWrite(ctx) {
  const { name, args } = ctx;
  if (name !== 'dd') return;
  const words = wordTexts(args);
  for (let i = 0; i < words.length; i++) {
    const w = words[i];
    let target = '';
    if (w.startsWith('of=')) {
      target = w.slice(3).trim();
      // of= 空格形态（of= /tmp/x）：of= 后跟独立 word 是目标
      if (target === '' && i + 1 < words.length) target = words[i + 1];
    } else {
      continue;
    }
    if (isDevNull(target)) continue; // /dev/null 豁免（与 STORAGE 族同一 isDevNull）
    if (!/^\/dev\/(sd|hd|nvme|mmcblk|vd)[0-9]*/.test(target)) {
      hit('soft', R.WRITE, 'dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）', '写入未用 Edit/Write');
    }
    break;
  }
}

// ============ 族 12：OVERWRITE 覆盖清空（region 12，backup） ============
// 防什么：裸重定向清空（> file / : > file）、rsync 删除族——清空/删除已有内容。
// 级别理由：backup=备份能解除（仓内目标在备份范围内；校验由外壳做 300 秒新鲜度窗口）。
// 命中点：本族 judge 一处（rsync）+ stage 一处（裸重定向）。
// 判定模型：rsync 逐参数 word 判定（不用拼接全文子串——路径等参数值含选项字样不参与判定）。
//   触发集合（rsync 3.2.7 --help 实测）：--delete 前缀族（--delete/--delete-before/--delete-during/
//   --delete-after/--delete-delay/--delete-excluded/--delete-missing-args）+ --del（--delete-during
//   的别名）+ --remove-source-files（发送端删源，"rsync 版移动"）；
//   豁免=--dry-run 精确 + -n（即 --dry-run 短形态，含 -an 组合形态）；
//   --force/--max-delete 是删除族的修饰（无独立删除动作），不在触发集合。
// 降级表项 FALLBACK_OVERWRITE（backup 类降级拦死：降级无备份校验能力，宁拦勿放）；
// 裸重定向降级谓词只认段首/连接符后紧跟 > 形态（echo hi > file 等有命令重定向不命中）。
const FALLBACK_OVERWRITE = [
  [(t) => /(^|\s)rsync\s+[^|]*(--delete|--del(\s|$)|--remove-source-files)/.test(t) && !/(^|\s)--dry-run(\s|$)/.test(t) && !/(^|\s)-[a-zA-Z]*n[a-zA-Z]*(\s|$)/.test(t), () => hit('dead', R.OVERWRITE, 'rsync 删除族（解析降级备用拦死）', '彻底不可逆')],
  [(t) => /(^|[;&|]\s*)>\s*\S/.test(t) || /(^|[;&|]\s*):\s*>\s*\S/.test(t), () => hit('dead', R.OVERWRITE, '裸重定向清空（解析降级备用拦死）', '彻底不可逆')],
];
function judgeRsync(ctx) {
  const { name, args } = ctx;
  if (name === 'rsync') {
    const words = wordTexts(args);
    const hasDelete = words.some((w) => w.startsWith('--delete') || w === '--del' || w === '--remove-source-files');
    const hasDryRun = words.includes('--dry-run') || words.some((w) => /^-[a-zA-Z]*n[a-zA-Z]*$/.test(w));
    if (hasDelete && !hasDryRun) {
      hit('backup', R.OVERWRITE, 'rsync 删除同步（--delete 族/--del/--remove-source-files，逐参数判定）', '可逆破坏待备份');
    }
    return;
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

// ============ 族 13：EVIDENCE 证据纪律（region 13，soft） ============
// 防什么：截断（head/tail/cut/grep -m/git log 条数）、筛选（grep -v）、组合筛选——
//   本仓库 Wi-Fi 栈是静默失败系统，完整原始数据是唯一可靠基础。
// 级别理由：soft=证据纪律（截断/筛选直接改变结论可靠性）。
// 命中点：本族 judge 一处（judgeEvidence：head/tail/grep/rg/cut + awk/sed -n 物理禁用——
//   awk/sed -n 的"物理禁用"本质是证据纪律，从写入判定拆归本族；sed 与 WRITE 族双挂，
//   WRITE 族先判 -i）+ stage 一处（judgeFilterCombo 组合筛选）。
// 指针：git log 条数判定在 GIT 族（与 gitSubcmd 耦合），命中本族 region。
// 降级表项：无——降级路径只扫死形态（截断/筛选在解析降级时不拦，已知面）。
const FILTER_TOOLS = /^(grep|rg|cut|sed|awk)$/; // 消费点：judgeFilterCombo 组合筛选计数（1处，单一来源）
// 只数丢数据工具：grep/rg 过滤丢行、cut 取列丢列、sed/awk 动作不定（可能 d/q 丢行），保守计入。
// sort/uniq 不计入：排序不丢数据、uniq 只丢重复副本（不缩小证据面），grep|sort 过滤加排序不算组合筛选。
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
    return;
  }
  if (name === 'awk') {
    hit('soft', R.EVIDENCE, 'awk 已物理禁用（head/tail 被拦后用 awk 可实现同款截断，禁止名单列不完，故整命令拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）', '证据截断');
    return;
  }
  if (name === 'sed') {
    const words = wordTexts(args);
    // sed -n 证据截断判定；sed -i 原地修改归 WRITE 族（分派表双挂，WRITE 族先判 -i——
    // sed -i -n 同 soft 桶，先命中 WRITE 与本迁移前 if-else if 序一致）
    if (words.includes('-n')) {
      hit('soft', R.EVIDENCE, 'sed -n 已物理禁用（与 awk 同因：head/tail 被拦后实现同款截断）；读文件用 Read 工具（行号锚定、可分段）、提取用 grep -E 正向匹配', '证据截断');
      return;
    }
    // d/q 动作：d 删除行（同 grep -v 排除式筛选）、q 提前退出（实测 sed 10q 等价 head -10 截断）。
    // 已知边界：$q 输出全量不截断同拦（等价 cat 的无用形态，零实际损失）。
    for (const sc of sedScripts(args)) {
      const h = sedScriptHits(sc);
      if (h.d) {
        hit('soft', R.EVIDENCE, 'sed d 动作删除行（排除式筛选，同 grep -v 丢证据；排除请用 grep -E 正向匹配）', '证据筛选');
        return;
      }
      if (h.q) {
        hit('soft', R.EVIDENCE, 'sed q 动作提前退出（实测 sed 10q 等价 head -10 截断；读文件用 Read 工具）', '证据截断');
        return;
      }
    }
    return;
  }
}
// 组合筛选（≥2 个丢数据筛选工具）——整个命令串计数；
// 与单工具截断同 soft 桶时由 hit「每桶只记第一个」占位，先命中者胜，无需前置短路
function judgeFilterCombo(ctx) {
  const { allCmds } = ctx;
  let filterTools = 0;
  for (const cmd of allCmds) {
    const n = baseName(commandNameOf(cmd));
    if (FILTER_TOOLS.test(n)) filterTools++;
  }
  if (filterTools >= 2) {
    hit('soft', R.EVIDENCE, `复杂组合筛选（${filterTools} 个筛选工具组合）——筛选面过小/过于复杂`, '证据筛选');
  }
}

// ============ 族 14：CODE_EXEC 任意代码执行（region 14，dead） ============
// 防什么：未审代码执行——eval、解释器内联（-c/-e/-r）、命令替换 $( )/反引号、
//   heredoc 读脚本、参数位置解释器。代码内容不可审，用户无法验证。
// 级别理由：dead=备份也解除不了（执行的副作用不可回滚）。
// 命中点：本族 judge 一处（judgeCodeExec 命令级内联）+ stage 三处（judgeSubstitution
//   命令替换 / judgeHeredoc / judgeParamInterpreter）。降级表项 FALLBACK_CODE_EXEC。
// 边界：远程代码经管道（curl|sh）归 PIPE_EXEC 族（region 3）。
// 解释器内联（python -c / node -e / perl -e / ruby -e / php -r）一律拦死（内容不可审），
//   不做特征判定——特征枚举不完，os.remove 等删除 API 可绕过；写文件有正规渠道 Edit/Write。
//   按语言区分内联选项：ruby -r 是 require（加载库）不拦只拦 -e；node --eval 等价 -e 必须拦；
//   长选项（-- 开头）不参与短选项前缀匹配（--expose-gc 等正常选项不误拦）。
const INLINE_OPT = new Map([ // 解释器→内联选项短前缀（单一来源，judgeCodeExec 查表，新增解释器只加表项）
  ['python', '-c'], ['python3', '-c'], ['node', '-e'], ['perl', '-e'], ['ruby', '-e'], ['php', '-r'],
]);
function judgeCodeExec(ctx) {
  const { name, args } = ctx;
  if (name === 'eval') {
    hit('dead', R.CODE_EXEC, 'eval 执行任意字符串（内容不可审，用户无法验证）', '任意代码执行');
    return;
  }
  // 命令替换由本族 judgeSubstitution 全局处理（主流程最早执行）——不在此重复
  if (name === 'bash' || name === 'sh' || name === 'zsh' || name === 'dash') {
    // -c 支持粘连形态（sh -c"ls"、sh -c"rm -rf /"——concatenation 节点 text 以 -c 开头，实测）；
    // 长选项（-- 开头）不参与 -c 前缀匹配（--command 显式处理，其他 -- 开头不误拦）
    if (args.some((a) => a.text === '--command' || (a.text.startsWith('-c') && !a.text.startsWith('--')))) {
      hit('dead', R.CODE_EXEC, `解释器内联执行（${name} -c，代码内容不可审；脚本文件 ${name} script.sh 放行）`, '任意代码执行');
    }
    return;
  }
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
// 命令替换 $()/反引号：语法树节点检测（任何命令，含双引号内嵌与嵌套——实测）；
// 单引号 raw_string、注释 comment 天然不含此节点，零误拦
function judgeSubstitution(ctx) {
  if (ctx.hasSubstitution) {
    hit('dead', R.CODE_EXEC, '命令替换 $(...) 或反引号（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）', '任意代码执行');
  }
}
// 解释器从 heredoc 读取脚本（sh << EOF / <<EOF sh）：脚本内容作为代码执行、内容不可审。
// cat << EOF（非解释器）放行。双形态判定：
//   形态一（后缀）：容器内有 command（sh << EOF）→ unwrapExecHeredocName 处理执行器包装；
//   形态二（前缀）：容器内无 command（<<EOF sh）→ heredoc_redirect 内第一个 word 是解释器
//   （实测树结构：heredoc_redirect(<<, heredoc_start, word, ...)）。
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
// 名单（find/xargs/env/nice/timeout/nohup）与共享层 EXEC_WRAPPERS 名单不同：
//   此处语义是"参数位置可能藏解释器的命令"（含 find/xargs），EXEC_WRAPPERS 语义是
//   "分派前剥离的执行器包装"——两名单重叠 4 项（env/nice/timeout/nohup）但语义各自独立。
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
const FALLBACK_CODE_EXEC = [
  [(t) => /(^|\s)(eval|bash|sh|zsh|dash)\s+(-c|--command)/.test(t), () => hit('dead', R.CODE_EXEC, '解释器内联执行（代码内容不可审）', '任意代码执行')],
  [(t) => /\$\(/.test(t), () => hit('dead', R.CODE_EXEC, '命令替换 $(...)（动态构造命令，用户不可审）', '任意代码执行')],
];

// ============ 命令分派表（命令名 → judge 数组；judge 按危险族组织） ============
// 一个命令可挂多个 judge（双挂形态：perl=-pi 原地修改+内联代码；sed=-i 写入+-n 证据；
//   dd=按 of= 目标互斥命中 STORAGE 或 WRITE）；数组内顺序=同 action 桶先命中序。
const COMMAND_RULES = new Map([
  ['git', [judgeGit]],                                                           // GIT 族
  ['rm', [judgeDestroy]], ['unlink', [judgeDestroy]], ['truncate', [judgeDestroy]],
  ['find', [judgeDestroy]], ['xargs', [judgeDestroy]],                           // DESTROY 族
  ['mv', [judgeMvForce]],                                                        // MV_FORCE 族
  ['crontab', [judgeCrontabDel]],                                                // CRONTAB_DEL 族
  ['tee', [judgeWrite]], ['cat', [judgeWrite]], ['echo', [judgeWrite]],
  ['printf', [judgeWrite]], ['tr', [judgeWrite]], ['sort', [judgeWrite]],
  ['uniq', [judgeWrite]],                                                        // WRITE 族
  ['sed', [judgeWrite, judgeEvidence]],                                          // WRITE+EVIDENCE 双挂（-i/-n）
  ['dd', [judgeDdStorage, judgeDdWrite]],                                        // STORAGE+WRITE 双挂（of= 目标互斥）
  ['perl', [judgeWrite, judgeCodeExec]],                                         // WRITE+CODE_EXEC 双挂（-pi/-e）
  ['awk', [judgeEvidence]],                                                      // EVIDENCE 族（整命令物理禁用）
  ['head', [judgeEvidence]], ['tail', [judgeEvidence]], ['grep', [judgeEvidence]],
  ['rg', [judgeEvidence]], ['cut', [judgeEvidence]],                             // EVIDENCE 族
  ['eval', [judgeCodeExec]], ['bash', [judgeCodeExec]], ['sh', [judgeCodeExec]],
  ['zsh', [judgeCodeExec]], ['dash', [judgeCodeExec]], ['python', [judgeCodeExec]],
  ['python3', [judgeCodeExec]], ['node', [judgeCodeExec]], ['ruby', [judgeCodeExec]],
  ['php', [judgeCodeExec]],                                                      // CODE_EXEC 族
]);
// 未登记命令默认分派：PRIV/REMOTE/SYSTEM/STORAGE/KILL/OVERWRITE 六族 judge。
// 数组顺序=六族判定序；各族按 name 互斥判定（命中其一后其余不命中）。
const DEFAULT_JUDGES = [judgePriv, judgeRemote, judgeSystem, judgeStorage, judgeKill, judgeRsync];

// ============ 主流程 ============
// 降级表汇总：各族降级表项的拼接。顺序有语义——同 action 桶先命中者胜；
// 前 8 项排列保持迁移前表项相对序（rm → -c/$( → reboot 系 → mkfs 族 → truncate → kill 族 → git push），
// 后续族项（GIT 补充/PIPE_EXEC/OVERWRITE）按族序追加。
const FALLBACK_TABLE = [
  ...FALLBACK_DESTROY_RM,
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

// 匹配源协议：阶段一/二用语法树节点，阶段三用 root/allCmds，降级用 cmdText 原始串。
// 四段顺序执行（顺序有语义）：
//   解析 → 阶段一（命令替换全局，hasSubstitution） → 阶段二（逐命令分派，name/base/args/redirs/gitlogSeen） → 阶段三（跨命令，root/allCmds） → finalDecision
function analyze(cmdText) {
  resetHits();
  // 预算默认值 200ms/50000 节点；环境变量口子仅供测试强制降级用例注入（ANALYZER_MAX_NODES=1
  // 确定性强制降级走降级分支——时间预算有竞争不用 TIMEOUT 注入，见测试脚本降级段注释）；
  // 降级方向是宁拦勿放，注入只可能多拦不可能少拦，无绕过风险
  const r = parse(cmdText, { timeoutMs: Number(process.env.ANALYZER_TIMEOUT_MS) || 200, maxNodes: Number(process.env.ANALYZER_MAX_NODES) || 50000 });
  if (!r.ok) {
    // ==== 解析降级（tree-sitter 预算耗尽/aborted）====
    // 各族降级表项汇总于 FALLBACK_TABLE——新增降级形态只加所属族章的表项；
    // 与语法树路径互斥：r.ok 时走各章 judge 与 stage，此处只服务解析失败，宁拦勿放；
    // 与主表的语义对齐由测试脚本强制降级用例（ANALYZER_MAX_NODES=1 确定性注入）逐表项锁定
    for (const [pred, act] of FALLBACK_TABLE) if (pred(cmdText)) act();
    return finalDecision();
  }
  const root = r.rootNode;
  // hasError 降级树（畸形输入：未闭合引号/未完结构）——官方约定调用方按"无法分析"降级处理：
  // 正常判定照旧执行（残缺树仍可用），但末尾追加降级表补扫（补扫只填未占位的 action 桶，
  // 不可能少拦）；畸形输入在 AI 会话实测常见（用户观察）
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

  // 统一上下文（judge/stage 共用）
  const ctx = { name: '', base: '', args: [], redirs: [], cmdText, root, allCmds, hasSubstitution, gitlogSeen: false };

  // ==== 阶段一：命令替换全局 ====
  // 最早执行：任何命令含 command_substitution 节点（$()/反引号/双引号内嵌/嵌套）即 dead。
  // 在分派循环前拦截，保证 judgeCodeExec 无需重复检查命令替换。
  judgeSubstitution(ctx);

  // ==== 阶段二：逐命令分派 ====
  // 对语法树每个 command 节点：取命令名 → 执行器剥离（EXEC_WRAPPERS 包装取真实命令）→
  // basename 归一（/sbin/reboot → reboot）→ 查 COMMAND_RULES 分派表 → 逐个 judge(ctx)。
  // 未登记命令走 DEFAULT_JUDGES（PRIV/REMOTE/SYSTEM/STORAGE/KILL/OVERWRITE 六族）。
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
    ctx.redirs = redirsOf(cmd);
    ctx.gitlogSeen = pipelineGitlog;

    const judges = COMMAND_RULES.get(base) ?? DEFAULT_JUDGES;
    for (const j of judges) j(ctx);
  }

  // ==== 阶段三：跨命令判定 ====
  // 单命令内判定（阶段二）覆盖不到的组合形态，按顺序执行（顺序 = 数组顺序）：
  //   裸重定向（OVERWRITE 族）→ 管道远程执行（PIPE_EXEC 族）→ 组合筛选（EVIDENCE 族）→
  //   heredoc 解释器（CODE_EXEC 族）→ 参数位置解释器（CODE_EXEC 族）。
  judgeBareRedirect(ctx);
  judgePipelineExec(ctx);
  judgeFilterCombo(ctx);
  judgeHeredoc(ctx);
  judgeParamInterpreter(ctx);

  // ==== hasError 补扫（双保险）：降级树判定后追加降级表扫描原始文本 ====
  if (needFallbackScan) {
    for (const [pred, act] of FALLBACK_TABLE) if (pred(cmdText)) act();
  }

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
