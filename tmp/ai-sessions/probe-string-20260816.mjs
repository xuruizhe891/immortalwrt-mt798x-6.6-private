// 精确 dump string 节点内部结构（2026-08-16 当次）——命令替换检测设计依赖
import { parse, descendantsOfType } from '/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks/tree-sitter-bash.mjs';

const D = String.fromCharCode(36);
const samples = [
  'echo "abc' + D + '(ls)"',
  'echo "' + D + '(date)"',
  'echo "x' + D + '(a ' + D + '(b))"',
];

function sexp(node, depth) {
  const ind = '  '.repeat(depth);
  if (node.children.length === 0) {
    return ind + node.type + (node.isNamed ? '<' + JSON.stringify(node.text.slice(0, 40)) + '>' : '[' + JSON.stringify(node.text.slice(0, 40)) + ']');
  }
  const parts = node.children.map((c) => sexp(c, depth + 1));
  return ind + node.type + ' {\n' + parts.join('\n') + '\n' + ind + '}';
}

for (const s of samples) {
  const r = parse(s, { timeoutMs: 200, maxNodes: 50000 });
  console.log('=== ' + s + (r.ok && r.hasError ? ' [hasError]' : ''));
  if (!r.ok) { console.log('    [aborted]'); continue; }
  // 找 string 节点并 dump
  const strings = descendantsOfType(r.rootNode, 'string');
  for (const st of strings) {
    console.log('string node children:');
    console.log(sexp(st, 1));
  }
  // 找 command_substitution
  const subs = descendantsOfType(r.rootNode, 'command_substitution');
  console.log('command_substitution count: ' + subs.length);
  for (const sub of subs) {
    console.log('  sub text: ' + JSON.stringify(sub.text));
  }
}
