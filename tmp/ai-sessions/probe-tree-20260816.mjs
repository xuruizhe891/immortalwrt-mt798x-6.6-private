// 语法树行为探测（2026-08-16 当次）——设计依赖事实，先实测再定方案
import { parse, descendantsOfType } from '/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks/tree-sitter-bash.mjs';

const D = String.fromCharCode(36); // $ 字面量，避免源文件含 $(
const samples = [
  ['head -5 file', 'head 短选项数字'],
  ['head -n 5 file', 'head -n 数字'],
  ['head --lines=5 file', 'head 长选项等号'],
  ['head -300 file', 'head 大数字'],
  ['mv -- -f /tmp/x', 'mv 双横线分隔符'],
  ['mv -nf a b', 'mv 组合短选项'],
  ['mv /tmp/a /tmp/b-f', 'mv 路径含 -f 子串'],
  ['echo "abc' + D + '(ls)"', '双引号内命令替换'],
  ["echo 'abc' + D + '(ls)'", '单引号内命令替换'],
  ['# comment ' + D + '(rm -rf /)', '注释内命令替换'],
  ['git -C /path log -5', 'git -C 路径 log'],
  ['LANG=C git log', '赋值前缀 git'],
  ['grep -v foo file', 'grep -v 选项'],
  ['grep -v2 foo file', 'grep -v2 参数形态'],
  ['timeout 5 bash -c ls', 'timeout 包装 bash -c'],
];

function dump(src) {
  const r = parse(src, { timeoutMs: 200, maxNodes: 50000 });
  if (!r.ok) { console.log('=== ' + src + '\n    [aborted]'); return; }
  console.log('=== ' + src + (r.hasError ? ' [hasError]' : ''));
  const cmds = descendantsOfType(r.rootNode, 'command');
  for (const c of cmds) {
    const parts = c.children.map((ch) => ch.type + (ch.isNamed ? '<' + JSON.stringify(ch.text) + '>' : '[' + JSON.stringify(ch.text) + ']'));
    console.log('    command: ' + parts.join(' '));
  }
  // 顶层非 command 节点
  const others = [];
  for (const ch of r.rootNode.children) {
    if (ch.type !== 'command') others.push(ch.type + '<' + JSON.stringify(ch.text.slice(0, 30)) + '>');
  }
  if (others.length > 0) console.log('    root others: ' + others.join(' '));
}

for (const [s] of samples) dump(s);
