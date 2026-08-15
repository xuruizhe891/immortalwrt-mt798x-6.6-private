// 新版判定层冒烟测试（2026-08-16 当次）
import { execFileSync } from 'node:child_process';

const D = String.fromCharCode(36);
const B = String.fromCharCode(96); // 反引号
const cases = [
  ['mv /tmp/a /tmp/b-f', '旧误拦-路径含f', 'allow'],
  ['echo \'abc' + D + '(ls)\'', '旧误拦-单引号', 'allow'],
  ['# comment ' + D + '(rm -rf /)', '旧误拦-注释', 'allow'],
  ['mv -- -f /tmp/x', '旧误拦-双横线后', 'allow'],
  ['head -5 file', '应拦-截断', 'soft'],
  ['git log -5', '应拦-gitlog', 'soft'],
  ['rm -rf /tmp/x', '应拦-删除', 'dead'],
  ['git push', '应拦-push', 'ask'],
  ['sudo ls', '应拦-提权', 'ask'],
  ['reboot', '应拦-重启', 'dead'],
  ['grep -v foo file', '应拦-筛选', 'soft'],
  ['grep -v2 foo file', '旧误拦-应放', 'allow'],
  ['grep -m5 pattern file', '应拦-粘连m5', 'soft'],
  ['head -n300 file', '应拦-粘连n300', 'soft'],
  ['git log --max-count=5', '应拦-长选项', 'soft'],
  ['bash -c "ls"', '应拦-解释器', 'dead'],
  ['echo ' + D + '(ls)', '应拦-命令替换', 'dead'],
  ['echo ' + B + 'ls' + B, '应拦-反引号', 'dead'],
  ['echo "x' + D + '(ls)y"', '应拦-双引号内嵌', 'dead'],
  ['head -300 file', '应放-300行', 'allow'],
  ['git log --since=2026-07-15', '应放-since', 'allow'],
  ['cat file', '应放-读文件', 'allow'],
  ['git status', '应放-状态', 'allow'],
  ['git log --max-count=300 -60', '应放-300条', 'allow'],
  ['tail -f file', '应放-tail -f', 'allow'],
  ['grep -m 300 pattern file', '应放-300匹配', 'allow'],
  ['mv -nf a b', '应拦-组合选项', 'dead'],
  ['crontab -l', '应放-crontab -l', 'allow'],
  ['git reset -- file', '应放-reset文件', 'allow'],
  ['git checkout -- file', '应拦-checkout文件', 'backup'],
];

let pass = 0;
let fail = 0;
for (const [cmd, note, expect] of cases) {
  try {
    const out = execFileSync('node', ['bash-analyzer.mjs'], { input: cmd, encoding: 'utf8' });
    const d = JSON.parse(out);
    const ok = d.action === expect;
    if (ok) pass++;
    else fail++;
    console.log((ok ? 'PASS' : 'FAIL') + ' | ' + cmd + ' | ' + note + ' | expect=' + expect + ' got=' + d.action + (ok ? '' : ' [' + out.trim() + ']'));
  } catch (e) {
    fail++;
    console.log('ERR | ' + cmd + ' | ' + e.message);
  }
}
console.log('结果: ' + pass + ' PASS / ' + fail + ' FAIL');
