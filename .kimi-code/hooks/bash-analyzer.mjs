#!/usr/bin/env node
// bash 命令分析器（tree-sitter-bash 语法树 + 规则表）——01-bash-guard.sh 的判定层
// 输入：stdin 读入 command 字符串（原始 Bash 工具命令）
// 输出：stdout JSON {action, region, label, reason}（动作 ask/dead/backup/soft 之一）
//      或 {action:"allow"}
// 规则语义与 2026-08-15 版 01-bash-guard.sh 逐区域对照迁移（迁移对照表见
// tmp/ai-sessions/20260816-hook重构方案-tree-sitter.md 第 3 节）
// 依赖：同目录 tree-sitter-bash.mjs（官方 kimi-code 仓库 dist 拷贝，
//       来源 commit a23680e293155f10447626defaa45c8b55236a7e，hash fcf39bab...）

import { parse, descendantsOfType } from './tree-sitter-bash.mjs';

// ============ 常量（从 01-bash-guard.sh 常量区迁移，语义不变） ============
const THRESHOLD_LINES = 300;      // head/tail 截断行数阈值（N<300 拦）
const THRESHOLD_GITLOG = 50;      // git log 条数阈值（N≤50 拦）
const EXEC_WRAPPERS = /^(command|exec|builtin|env|nohup|time|setsid|nice|timeout)$/;
const INTERPRETERS = /^(bash|sh|zsh|dash|python3?|node|perl|ruby|php)$/;
const FILTER_TOOLS = /^(grep|rg|cut|sed|awk|sort|uniq)$/;
const KILL_SIGNALS = /^(9|KILL|SIGKILL)$/;
const SEND_METHODS = /(-X\s+(POST|PUT|PATCH|DELETE)|-X(POST|PUT|PATCH|DELETE)|-[dT]|--data|--upload-file|-F|--post-data|--post-file)/;
const SYS_SUB = /^(reboot|poweroff|halt|suspend)$/;
const INTERP_EXEC_PY = /os\.system|os\.popen|subprocess|Popen|__import__|exec\(/;
const INTERP_EXEC_NODE = /child_process|spawn|exec\(/;
const INTERP_EXEC_PL = /system\(|exec\(|open3/;
const INTERP_EXEC_RB = /system\(|exec\(/;
const INTERP_EXEC_PHP = /system\(|exec\(|passthru|shell_exec/;
const GIT_TABLE = [ // 子命令;动作;触发正则（空=无条件）;豁免正则（命中=放行）——与 01-bash-guard.sh 一致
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
const WRITE_CMDS = /^(cat|echo|printf|awk|tr|sort|uniq)$/; // 段内含重定向即 soft 11 的名单

// ============ 命中收集（四桶 + 优先级 ask>dead>backup>soft，语义与旧版一致） ============
const hits = { ask: null, dead: null, backup: null, soft: null };
const PRIORITY = ['ask', 'dead', 'backup', 'soft'];
function hit(action, region, label, reason) {
  if (hits[action] === null) hits[action] = { region, label, reason };
}
function finalDecision() {
  for (const a of PRIORITY) {
    if (hits[a] !== null) return { action: a, ...hits[a] };
  }
  return { action: 'allow' };
}

// ============ 语法树工具 ============
function nodeText(n) { return n ? n.text : ''; }
function commandNameOf(cmdNode) {
  const names = descendantsOfType(cmdNode, 'command_name');
  return names.length > 0 ? names[0].text : '';
}
// 参数序列：command_name 之后的非重定向子节点（word/number/string/concatenation/expansion...）
function argsOf(cmdNode) {
  const out = [];
  for (const c of cmdNode.children) {
    if (c.type === 'command_name') continue;
    if (c.type === 'file_redirect' || c.type === 'heredoc_redirect') continue;
    out.push(c);
  }
  return out;
}
function argsTextOf(cmdNode) { return argsOf(cmdNode).map(nodeText); }
// 递归收集全部命令节点（含命令替换/子 shell 内嵌套）
function allCommands(root) {
  return descendantsOfType(root, 'command');
}
function allRedirectedStatements(root) {
  return descendantsOfType(root, 'redirected_statement');
}

// ============ 规则：git（表驱动，迁移自 judge_git） ============
function gitSubcmd(args) {
  // 跳过赋值前缀（LANG=C git log——2026-08-16 行为对照修复）与选项值
  let i = 0;
  while (i < args.length && /^[A-Za-z_][A-Za-z0-9_]*=/.test(args[i])) { i += 1; }
  while (i < args.length) {
    const a = args[i];
    if (a === '-C' || a === '-c' || a === '--exec-path') { i += 2; continue; }
    if (a.startsWith('-')) { i += 1; continue; }
    return a;
  }
  return 'none';
}
function judgeGit(args) {
  const gsub = gitSubcmd(args);
  if (gsub === 'none') return;
  for (const [sub, act, trig, exempt] of GIT_TABLE) {
    if (sub !== gsub) continue;
    if (trig === null || trig.test(args.join(' '))) {
      if (exempt !== null && exempt.test(args.join(' '))) return;
      if (act === 'ask') hit('ask', 10, '向远端推送（git push，仓库与上游为单向 pull-only 关系）', '超出 AI 授权');
      else if (act === 'dead') hit('dead', 10, '删除未跟踪文件（git clean，不可逆；AI 删文件请用 gio trash）', '彻底不可逆');
      else hit('backup', 10, `git ${gsub}（可逆破坏，备份后放行）`, '可逆破坏待备份');
      return;
    }
  }
  if (gsub === 'log') {
    // git log 条数阈值：-n N / -N / --max-count=N 任一 ≤50 拦
    // 数字形态必须空格/行首前缀（--since=2026-07-15 的 -15 不匹配——2026-08-16 误拦修复）
    const joined = args.join(' ');
    const nums = [];
    const re = /(?:-n\s+(\d+)|(?:^|\s)-(\d+)(?:\s|$)|--max-count[= ](\d+))/g;
    let m;
    while ((m = re.exec(joined)) !== null) {
      nums.push(parseInt(m[1] ?? m[2] ?? m[3], 10));
    }
    if (nums.some((n) => n <= THRESHOLD_GITLOG)) {
      hit('soft', 13, `git log 自带条数限制（≤${THRESHOLD_GITLOG} 条，与 head 阈值一致）`, '证据截断');
    }
  }
}

// ============ 规则：删除类（迁移自 judge_rm/unlink/truncate/find/xargs/mv/crontab） ============
function judgeDelete(name, args) {
  if (name === 'rm' || name === 'unlink') {
    hit('dead', 6, `直接删除（${name}，不可逆；删文件请用 gio trash 丢回收站）`, '彻底不可逆');
    return;
  }
  if (name === 'truncate') {
    hit('backup', 6, '清空文件（truncate，内容可备份恢复；清空日志等正当用途）', '可逆破坏待备份');
    return;
  }
  if (name === 'find') {
    const joined = args.join(' ');
    if (/(-delete|-exec\s+rm)/.test(joined)) {
      hit('dead', 6, '批量删除（find -delete / -exec rm）', '彻底不可逆');
    }
    return;
  }
  if (name === 'xargs') {
    if (args.some((a) => a === 'rm')) {
      hit('dead', 6, '批量删除（xargs rm 管道批量）', '彻底不可逆');
    }
    return;
  }
  if (name === 'mv') {
    const joined = args.join(' ');
    if (/(-f\b|--force\b|-[bintuv]*f[bintuv]*)/.test(joined)) {
      hit('dead', 7, '强制覆盖移动（mv -f 及组合形态如 -nf，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）', '彻底不可逆');
    }
    return;
  }
  if (name === 'crontab') {
    const joined = args.join(' ');
    if (/(-r|-ir)(\s|$)/.test(joined)) {
      hit('dead', 5, '删除全部定时任务（crontab -r/-ir——含仓库每 6 小时自动备份任务，不可逆且无备份；-l/-e 放行）', '彻底不可逆');
    }
  }
}

// ============ 规则：写入强制（迁移自 judge_cat/echo/printf/tee/sed/perl/awk/tr/sort/uniq） ============
function judgeWrite(name, args, redirs) {
  // redirs: [{target}] 该命令关联的重定向目标列表（file_redirect 的 word 文本）
  if (name === 'tee') {
    hit('soft', 11, 'tee 写文件（命令名即写入；写文件请用 Edit/Write）', '写入未用 Edit/Write');
    return;
  }
  if (name === 'awk') {
    hit('soft', 13, 'awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）', '证据截断');
    return;
  }
  if (WRITE_CMDS.test(name)) {
    for (const t of redirs) {
      if (t === '/dev/null' || /^\/dev\/null[0-9]*$/.test(t)) continue; // 有意修正：/dev/null 非文件写入
      hit('soft', 11, `${name} 重定向写入（写文件请用 Edit/Write）`, '写入未用 Edit/Write');
      break;
    }
    return;
  }
  if (name === 'sed') {
    const joined = args.join(' ');
    if (/sed -i/.test(joined) || args.includes('-i')) {
      hit('soft', 11, 'sed -i 原地修改', '写入未用 Edit/Write');
    } else if (args.includes('-n') || / -n\b/.test(joined)) {
      hit('soft', 13, 'sed -n 已物理禁用（与 awk 同因：head/tail 被拦后实现同款截断）；读文件用 Read 工具（行号锚定、可分段）、提取用 grep -E 正向匹配', '证据截断');
    }
    return;
  }
  if (name === 'perl') {
    const joined = args.join(' ');
    if (/perl -pi/.test(joined) || joined.includes('-pi')) {
      hit('soft', 11, 'perl -pi 原地修改', '写入未用 Edit/Write');
    }
    return;
  }
  if (name === 'dd') {
    const ofs = args.filter((a) => /^of=/.test(a));
    for (const of of ofs) {
      const target = of.slice(3).trim();
      if (/^\/dev\/null/.test(target)) continue; // /dev/null 豁免（安全操作）
      if (/^\/dev\/(sd|hd|nvme|mmcblk|vd)[0-9]*/.test(target)) {
        hit('dead', 8, '向块设备写入（dd of=/dev/，能毁备份盘本身）', '彻底不可逆');
      } else {
        hit('soft', 11, 'dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）', '写入未用 Edit/Write');
      }
      break;
    }
  }
}

// ============ 规则：证据纪律（迁移自 judge_head/tail/grep/cut + 组合筛选） ============
function judgeEvidence(name, args, gitlogSeen) {
  if (name === 'head' || name === 'tail') {
    const joined = args.join(' ');
    if (/-c\b/.test(joined)) {
      hit('soft', 13, `${name} -c 字节截断`, '证据截断');
      return;
    }
    // 提取数字：-n N / -N / --lines=N；数字形态必须空格/行首前缀
    // （file-5 的 -5 不匹配——2026-08-16 误拦修复，旧版 \bhead( -n? ?[0-9]+ 空格前缀同语义）
    const nums = [];
    const re = /(?:-n\s+(\d+)|--lines\s*=?\s*(\d+)|(?:^|\s)-(\d+)(?:\s|$))/g;
    let m;
    while ((m = re.exec(joined)) !== null) {
      nums.push(parseInt(m[1] ?? m[2] ?? m[3], 10));
    }
    if (name === 'tail' && /-f\b|--follow\b/.test(joined)) {
      // tail -f 持续跟踪非截断（带数字参数参与阈值）
      if (nums.length === 0) return;
      const fnum = nums[0];
      if (gitlogSeen && fnum > THRESHOLD_GITLOG) return;
      if (fnum < THRESHOLD_LINES) {
        hit('soft', 13, `tail -f -n ${fnum} 截断（少于 ${THRESHOLD_LINES} 行）`, '证据截断');
      }
      return;
    }
    if (nums.length === 0) {
      hit('soft', 13, `${name} 无数字参数截断或跳读形态（${name} +N 从第 N 行起跳读）`, '证据截断');
      return;
    }
    for (const num of nums) {
      if (gitlogSeen && num > THRESHOLD_GITLOG) continue;
      if (num < THRESHOLD_LINES) {
        hit('soft', 13, `${name} -${num} 截断（少于 ${THRESHOLD_LINES} 行）`, '证据截断');
        return;
      }
    }
    return;
  }
  if (name === 'grep' || name === 'rg') {
    const joined = args.join(' ');
    // -v/--invert-match：参数级精确匹配（word 参数形态 -v/-vn/-nv 等纯字母组合），
    // 排除路径/字符串子串（agent-core-v2 的 -v2——2026-08-16 误拦修复）
    if (args.some((a) => a === '--invert-match' || /^-[a-zA-Z]*v[a-zA-Z]*$/.test(a))) {
      hit('soft', 13, 'grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）', '证据筛选');
    }
    const re = /(?:-m\s+(\d+)|--max-count\s*=?\s*(\d+))/g;
    let m;
    while ((m = re.exec(joined)) !== null) {
      const num = parseInt(m[1] ?? m[2], 10);
      if (num < THRESHOLD_LINES) {
        hit('soft', 13, `grep/rg -m ${num} 匹配数截断（少于 ${THRESHOLD_LINES}）`, '证据筛选');
        break;
      }
    }
    return;
  }
  if (name === 'cut') {
    if (args.includes('-c')) {
      hit('soft', 13, 'cut -c 字符截断（与 head -c 字节截断同类）', '证据截断');
    }
  }
}

// ============ 规则：任意代码执行（迁移自 judge_eval/bash/sh/zsh/dash + 命令替换 + 内联特征 + heredoc） ============
function judgeCodeExec(name, args, hasSubstitution, cmdText) {
  if (name === 'eval') {
    hit('dead', 14, 'eval 执行任意字符串（内容不可审，用户无法验证）', '任意代码执行');
    return;
  }
  // 命令替换 $(...) 无条件拦（宁可多拦，与旧版测试 385-389 背书一致）
  if (hasSubstitution) {
    hit('dead', 14, '命令替换 $(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）', '任意代码执行');
    return;
  }
  if (name === 'bash' || name === 'sh' || name === 'zsh' || name === 'dash') {
    // -c 支持粘连形态（sh -c"ls"——2026-08-16 行为对照修复）
    if (args.some((a) => a === '--command' || a === '-c' || a.startsWith('-c'))) {
      hit('dead', 14, `解释器内联执行（${name} -c，代码内容不可审；脚本文件 ${name} script.sh 放行）`, '任意代码执行');
    }
    return;
  }
  // 解释器内联含系统执行特征（python -c / node -e / perl -e / ruby -e / php -r）
  let interpFeature = null;
  if (/^python3?$/.test(name) && args.some((a) => a === '-c' || a.startsWith('-c'))) interpFeature = INTERP_EXEC_PY;
  else if (name === 'node' && args.some((a) => a === '--eval' || a === '-e' || a.startsWith('-e'))) interpFeature = INTERP_EXEC_NODE;
  else if (name === 'perl' && args.some((a) => a === '-e' || a.startsWith('-e'))) interpFeature = INTERP_EXEC_PL;
  else if (name === 'ruby' && args.some((a) => a === '-e' || a.startsWith('-e'))) interpFeature = INTERP_EXEC_RB;
  else if (name === 'php' && args.some((a) => a === '-r' || a.startsWith('-r'))) interpFeature = INTERP_EXEC_PHP;
  if (interpFeature !== null && interpFeature.test(cmdText)) {
    hit('dead', 14, `解释器内联执行系统命令（${name} 内含执行特征，代码内容不可审；纯数据处理与写文件放行）`, '任意代码执行');
  }
}

// ============ 规则：辅助区（迁移自 judge_ask_priv/remote/curl/dead_sys/init/systemctl/mkfs/parted/fdisk/kill/rsync/bare_gt） ============
function judgeAux(name, args, cmdText, hasBareRedirect) {
  if (name === 'sudo' || name === 'su' || name === 'pkexec') {
    hit('ask', 1, `提权操作（${name}，AI 会话没有密码无法完成）`, '超出 AI 授权');
    return;
  }
  if (name === 'ssh' || name === 'scp') {
    hit('ask', 2, `远程连接/传输（${name}，AI 会话无远程凭据，需用户配合执行）`, '超出 AI 授权');
    return;
  }
  if (name === 'curl' || name === 'wget') {
    if (SEND_METHODS.test(args.join(' '))) {
      hit('ask', 3, '向外部服务发送数据（curl/wget 上传或 POST/PUT）', '超出 AI 授权');
    }
    return;
  }
  if (name === 'reboot' || name === 'shutdown' || name === 'poweroff' || name === 'halt' || name === 'kexec' || name === 'suspend') {
    hit('dead', 4, `系统重启/关机/挂起（${name}）`, '彻底不可逆');
    return;
  }
  if (name === 'init' && /(^|\s|\/)init\s+[06](\s|$)/.test(cmdText)) {
    hit('dead', 4, '系统重启/关机（init 6/0）', '彻底不可逆');
    return;
  }
  if (name === 'systemctl') {
    if (args.some((a) => SYS_SUB.test(a))) {
      hit('dead', 4, '系统重启/关机/挂起（systemctl 子命令）', '彻底不可逆');
    }
    return;
  }
  if (/^mkfs/.test(name)) {
    hit('dead', 8, '格式化（mkfs，能毁备份盘本身）', '彻底不可逆');
    return;
  }
  if (name === 'parted' || name === 'fdisk') {
    if (!(args.includes('-l') || args.includes('--list'))) {
      hit('dead', 8, `分区操作（${name}，能毁备份盘本身；查看分区信息请用 lsblk）`, '彻底不可逆');
    }
    return;
  }
  if (name === 'kill') {
    const joined = args.join(' ');
    if (/(-9\b|-KILL\b|-SIGKILL\b|-s[ =]\s*(9|KILL|SIGKILL)\b|--signal\s*[= ]\s*(9|KILL|SIGKILL)\b)/.test(joined)) {
      hit('dead', 9, '强制杀进程（kill 信号 9/KILL，影响运行态，备份无法恢复）', '彻底不可逆');
    }
    return;
  }
  if (name === 'pkill' || name === 'killall') {
    hit('dead', 9, `强制杀进程（${name} 影响运行态，备份无法恢复）`, '彻底不可逆');
    return;
  }
  if (name === 'rsync') {
    const joined = args.join(' ');
    if (!/--dry-run/.test(joined) && /--delete/.test(joined)) {
      hit('backup', 12, 'rsync --delete', '可逆破坏待备份');
    }
    return;
  }
  if (name === ':' && hasBareRedirect) {
    hit('backup', 12, '裸重定向清空（段首 > file、: > file 及无空格形态 >file、:>file）', '可逆破坏待备份');
  }
}

// ============ 主流程 ============
function analyze(cmdText) {
  const r = parse(cmdText, { timeoutMs: 200, maxNodes: 50000 });
  if (!r.ok) {
    // 解析预算耗尽（aborted）：降级为正则兜底扫描关键危险模式，宁拦勿放
    if (/rm(\s|$)/.test(cmdText)) hit('dead', 6, '直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）', '彻底不可逆');
    if (/(^|\s)(eval|bash|sh|zsh|dash)\s+(-c|--command)/.test(cmdText)) hit('dead', 14, '解释器内联执行（代码内容不可审）', '任意代码执行');
    if (/\$\(/.test(cmdText)) hit('dead', 14, '命令替换 $(...)（动态构造命令，用户不可审）', '任意代码执行');
    if (/(^|\s)(reboot|shutdown|poweroff|halt|kexec|suspend)(\s|$)/.test(cmdText)) hit('dead', 4, '系统重启/关机/挂起', '彻底不可逆');
    if (/(^|\s)git\s+push(\s|$)/.test(cmdText)) hit('ask', 10, '向远端推送（git push）', '超出 AI 授权');
    return finalDecision();
  }
  const root = r.rootNode;
  const hasSubstitution = descendantsOfType(root, 'command_substitution').length > 0;
  const allCmds = allCommands(root);

  // 命令替换 $(...) 无条件拦（任何命令，不依赖命令名分派）——宁可多拦，
  // 与旧版全文正则语义一致（2026-08-16 漏拦修复：原绑在 judgeCodeExec 分派内，
  // echo "$(ls)" 等非解释器命令永不检查）
  if (hasSubstitution) {
    hit('dead', 14, '命令替换 $(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）', '任意代码执行');
  }
  // 双引号字符串内嵌 $(...)（echo "$(ls)"）：语法树 string 节点内无 command_substitution
  // 子节点（实测），用全文正则兜底——转义 \$（ 除外（奇数反斜杠=字面量）
  if (hits.dead === null && /(^|[^\\])(\\\\)*\$\(/.test(cmdText)) {
    hit('dead', 14, '命令替换 $(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）', '任意代码执行');
  }

  // git log 场景标记（供 head/tail 用 50 阈值）：命令序列含 git log
  let gitlogSeen = false;

  // 主判定：每个命令节点（含命令替换内嵌套）
  for (const cmd of allCmds) {
    let name = commandNameOf(cmd);
    let args = argsTextOf(cmd);
    // 执行器剥离（command/exec/env/nice/timeout 等包装）——真实命令名取第一个非选项/非数字/非赋值参数
    if (EXEC_WRAPPERS.test(name)) {
      const cand = args.find((a) => !a.startsWith('-') && !/^\d+[smhd]?$/.test(a) && !/^[A-Za-z_][A-Za-z0-9_]*=/.test(a));
      if (cand !== undefined) {
        name = cand;
        args = args.slice(args.indexOf(cand) + 1);
      }
    }
    // 绝对路径命令名取 basename（/usr/bin/bash → bash）
    const base = name.includes('/') ? name.slice(name.lastIndexOf('/') + 1) : name;

    // git log 场景标记（供 head/tail 用 50 阈值）：git 子命令是 log
    // 用 gitSubcmd 判定（跳 --no-pager/-C path/赋值前缀——2026-08-16 行为对照修复）
    if ((name === 'git' || base === 'git') && gitSubcmd(args) === 'log') gitlogSeen = true;

    // 重定向收集（该命令关联的 file_redirect 目标）
    // 两种形态（官方 parse.test.ts 206/259 行实测确认）：
    //   后缀：cmd > out → redirected_statement(command, file_redirect)
    //   前缀：> a cmd x → command(file_redirect, command_name)（file_redirect 在 command 内）
    // 2026-08-16 官方测试对照修复：原实现只处理后缀形态，前缀重定向写入漏拦
    const redirs = [];
    for (const st of allRedirectedStatements(root)) {
      const stCmds = descendantsOfType(st, 'command');
      if (!stCmds.includes(cmd)) continue;
      for (const fd of descendantsOfType(st, 'file_redirect')) {
        const words = descendantsOfType(fd, 'word');
        if (words.length > 0) redirs.push(words[words.length - 1].text);
      }
    }
    for (const c of cmd.children) {
      if (c.type === 'file_redirect') {
        const words = descendantsOfType(c, 'word');
        if (words.length > 0) redirs.push(words[words.length - 1].text);
      }
    }

    if (base === 'git') judgeGit(args);
    else if (base === 'rm' || base === 'unlink' || base === 'truncate' || base === 'find' || base === 'xargs' || base === 'mv' || base === 'crontab') judgeDelete(base, args);
    else if (WRITE_CMDS.test(base) || base === 'tee' || base === 'sed' || base === 'awk' || base === 'dd') judgeWrite(base, args, redirs);
    else if (base === 'perl') { judgeWrite(base, args, redirs); judgeCodeExec(base, args, hasSubstitution, cmdText); } // perl 双判定：-pi 写入 + -e 执行特征（2026-08-16 漏拦修复）
    else if (base === 'head' || base === 'tail' || base === 'grep' || base === 'rg' || base === 'cut') judgeEvidence(base, args, gitlogSeen);
    else if (base === 'eval' || base === 'bash' || base === 'sh' || base === 'zsh' || base === 'dash' || base === 'python' || base === 'python3' || base === 'node' || base === 'ruby' || base === 'php') judgeCodeExec(base, args, hasSubstitution, cmdText);
    else judgeAux(base, args, cmdText, false);
  }

  // 裸重定向（段首 > file / : > file）：redirected_statement 无 command 且含 file_redirect
  // 排除 heredoc 前缀（<<EOF cat：输入重定向非清空——2026-08-16 官方测试对照补）
  for (const st of allRedirectedStatements(root)) {
    const stCmds = descendantsOfType(st, 'command');
    if (stCmds.length === 0) {
      // heredoc 前缀形态（<<EOF cat）：输入重定向非清空，跳过裸重定向判定
      if (descendantsOfType(st, 'heredoc_redirect').length > 0) continue;
      hit('backup', 12, '裸重定向清空（段首 > file 及无空格形态 >file）', '可逆破坏待备份');
      break;
    }
    const stName = commandNameOf(stCmds[0]);
    if (stName === ':') {
      hit('backup', 12, '裸重定向清空（: > file 及无空格形态 :>file）', '可逆破坏待备份');
      break;
    }
  }

  // 管道远程执行（curl/wget 输出交给解释器）——pipeline 全序列，任一解释器即拦
  const pipelines = descendantsOfType(root, 'pipeline');
  for (const pl of pipelines) {
    const plCmds = descendantsOfType(pl, 'command');
    const plNames = plCmds.map(commandNameOf).map((n) => (n.includes('/') ? n.slice(n.lastIndexOf('/') + 1) : n));
    for (let i = 0; i < plNames.length; i++) {
      if (plNames[i] === 'curl' || plNames[i] === 'wget') {
        for (let j = i + 1; j < plNames.length; j++) {
          let dst = plNames[j];
          let k = j;
          // 执行器包装（timeout 5 sh 等）：语法树里 sh 是 timeout 的参数（非独立 command），
          // 必须从执行器命令的参数中取候选命令名（2026-08-16 漏拦修复）
          while (k < plNames.length && EXEC_WRAPPERS.test(dst)) {
            const wArgs = argsTextOf(plCmds[k]);
            const cand = wArgs.find((a) => !a.startsWith('-') && !/^\d+[smhd]?$/.test(a) && !/^[A-Za-z_][A-Za-z0-9_]*=/.test(a));
            if (cand !== undefined) {
              dst = cand.includes('/') ? cand.slice(cand.lastIndexOf('/') + 1) : cand;
              break;
            }
            k++;
            dst = plNames[k];
          }
          if (INTERPRETERS.test(dst)) {
            hit('dead', 3, '管道执行远程代码（网络下载工具 curl/wget 的输出直接交给解释器执行未知代码）', '彻底不可逆');
            break;
          }
        }
      }
    }
  }

  // 组合筛选（≥2 筛选工具且含非 sort/uniq）——整个命令串计数（语义与旧版一致）
  if (hits.soft === null) {
    let filterTools = 0;
    let sortuniqOnly = true;
    for (const cmd of allCmds) {
      let n = commandNameOf(cmd);
      if (n.includes('/')) n = n.slice(n.lastIndexOf('/') + 1);
      if (FILTER_TOOLS.test(n)) {
        filterTools++;
        if (!/^(sort|uniq)$/.test(n)) sortuniqOnly = false;
      }
    }
    if (filterTools >= 2 && !sortuniqOnly) {
      hit('soft', 13, `复杂组合筛选（${filterTools} 个筛选工具组合）——筛选面过小/过于复杂`, '证据筛选');
    }
  }

  // 解释器从 heredoc 读取脚本（sh << EOF、<<EOF sh 前缀形态等）
  const heredocs = descendantsOfType(root, 'heredoc_redirect');
  for (const hd of heredocs) {
    // heredoc_redirect 的父 redirected_statement
    let st = hd.parent;
    while (st !== null && st.type !== 'redirected_statement') st = st.parent;
    if (st === null) continue;
    const stCmds = descendantsOfType(st, 'command');
    let hdName = '';
    if (stCmds.length > 0) {
      // 标准形态：redirected_statement(command(sh), heredoc_redirect)
      hdName = commandNameOf(stCmds[0]);
      if (EXEC_WRAPPERS.test(hdName)) {
        const hdArgs = argsTextOf(stCmds[0]);
        const cand = hdArgs.find((a) => !a.startsWith('-') && !/^\d+[smhd]?$/.test(a));
        if (cand !== undefined) hdName = cand;
      }
    } else {
      // 前缀形态（<<EOF sh）：heredoc_redirect 内第一个 word 是解释器
      // （官方 parse 实测：redirected_statement(heredoc_redirect(<<, heredoc_start, word, ...))，
      //  2026-08-16 官方测试对照补）
      const hdWords = descendantsOfType(hd, 'word');
      if (hdWords.length > 0) hdName = hdWords[0].text;
    }
    if (hdName.includes('/')) hdName = hdName.slice(hdName.lastIndexOf('/') + 1);
    if (INTERPRETERS.test(hdName)) {
      hit('dead', 14, `解释器从 heredoc 读取脚本（${hdName} << EOF，脚本内容作为代码执行，内容不可审）`, '任意代码执行');
      break;
    }
  }

  // 参数位置解释器 -c（find -exec sh -c 等）——非字面字符串参数（word 形态）才判定
  for (const cmd of allCmds) {
    const n = commandNameOf(cmd);
    if (n === 'find' || n === 'xargs' || n === 'env' || n === 'nice' || n === 'timeout' || n === 'nohup') {
      const words = [];
      for (const c of cmd.children) {
        if (c.type === 'word') words.push(c.text);
      }
      for (let i = 0; i < words.length; i++) {
        if (INTERPRETERS.test(words[i]) && (words[i + 1] === '-c' || words[i + 1] === '--command')) {
          hit('dead', 14, '解释器内联执行（参数位置解释器 -c，代码内容不可审）', '任意代码执行');
          break;
        }
      }
    }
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
