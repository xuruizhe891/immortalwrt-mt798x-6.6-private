// 方案审计补测（2026-08-16 当次）——粘连形态 / tail -f / 反引号
import { parse, descendantsOfType } from '/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks/tree-sitter-bash.mjs';

const samples = [
  ['grep -m5 pattern file', 'grep -m 粘连'],
  ['grep -m 5 pattern file', 'grep -m 空格'],
  ['head -n300 file', 'head -n 粘连'],
  ['tail -f -n 5 file', 'tail -f 带数字'],
  ['tail -f file', 'tail -f 无数字'],
  ['echo `ls`', '反引号命令替换'],
  ['echo "x`ls`y"', '双引号内反引号'],
  ['git log --max-count=5', 'git log 长选项等号'],
  ['git log --max-count 5', 'git log 长选项空格'],
  ['head -5n file', 'head 数字字母粘连'],
];

function dump(s) {
  const r = parse(s, { timeoutMs: 200, maxNodes: 50000 });
  if (!r.ok) { console.log('=== ' + s + '\n    [aborted]'); return; }
  console.log('=== ' + s + (r.hasError ? ' [hasError]' : ''));
  const cmds = descendantsOfType(r.rootNode, 'command');
  for (const c of cmds) {
    const parts = c.children.map((ch) => ch.type + (ch.isNamed ? '<' + JSON.stringify(ch.text) + '>' : '[' + JSON.stringify(ch.text) + ']'));
    console.log('    command: ' + parts.join(' '));
  }
  const subs = descendantsOfType(r.rootNode, 'command_substitution');
  if (subs.length > 0) console.log('    command_substitution: ' + subs.map((x) => JSON.stringify(x.text)).join(' | '));
  const strs = descendantsOfType(r.rootNode, 'string');
  for (const st of strs) {
    const inner = descendantsOfType(st, 'command_substitution');
    console.log('    string children has command_substitution: ' + inner.length);
  }
}

for (const [s] of samples) dump(s);
