#!/usr/bin/env python3
# 区域测试 03:树提取(判定层 argsOf / commandNameOf / baseName / redirsOf / isWriteRedirect)
# 断言依据: bash-analyzer.mjs 树提取区域当次重读代码; 命令名 string 分支已对齐官方 literalText
#   (含替换即动态, 见 commandNameOf 注释), 用例 5 锁定该修复.
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- commandNameOf 归一(baseName + 小写 + 去 .exe) ---
    dict(desc='绝对路径归一为basename', cmd='/sbin/reboot',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 reboot'}),
    dict(desc='大写命令名经归一小写判定', cmd='/sbin/REBOOT',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 reboot'}),
    dict(desc='点exe后缀剥离归一', cmd='rm.exe -rf /tmp/x',
         fields={'action': 'deny', 'region': 6, 'label': '直接删除 rm'}),
    # --- commandNameOf 字面与动态判定 ---
    dict(desc='双引号纯字面命令名可判定', cmd='"rm" -rf /tmp/x',
         fields={'action': 'deny', 'region': 6, 'label': '直接删除 rm'}),
    dict(desc='单引号纯字面命令名可判定', cmd="'rm' -rf /tmp/x",
         fields={'action': 'deny', 'region': 6, 'label': '直接删除 rm'}),
    dict(desc='双引号含替换按动态命令名拦截', cmd='"$cmd" foo',
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 动态命令名',
                 'reason': '内容不可审'}),
    dict(desc='拼接命令名按动态拦截', cmd='x$y foo',
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 动态命令名'}),
    dict(desc='空串命令名按空名拦截', cmd='"" foo',
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 动态命令名'}),
    # --- redirsOf 写方向与目标 ---
    dict(desc='写方向重定向被写入名单收集', cmd='echo hi > /tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'echo 重定向写入', 'kind': 'write'}),
    dict(desc='string目标去引号后按文件写入判定', cmd='echo hi > "out file"',
         fields={'action': 'discipline', 'region': 11, 'label': 'echo 重定向写入'}),
    dict(desc='读方向重定向不被收集', cmd='cat < /tmp/in.txt',
         fields={'action': 'allow'}, allow=True),
    dict(desc='贪心形态取首词目标使devnull豁免成立', cmd='cat > /dev/null arg',
         fields={'action': 'allow'}, allow=True),
    dict(desc='前缀重定向形态目标归后续命令', cmd='> /tmp/f echo hi',
         fields={'action': 'discipline', 'region': 11, 'label': 'echo 重定向写入'}),
    dict(desc='heredoc吞入的行上重定向不归外层命令', cmd='cat << EOF > /tmp/f\nxx\nEOF',
         fields={'action': 'allow'}, allow=True),
    # --- wordTexts 引号词(参数侧去引号) ---
    dict(desc='引号短选项经词表去引号命中', cmd='crontab "-r"',
         fields={'action': 'deny', 'region': 5, 'label': '删除全部定时任务 crontab -r/-ir'}),
    dict(desc='引号信号数字经词表去引号命中', cmd='kill "-9"',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='引号子命令经词表去引号命中', cmd='git "push" origin main',
         fields={'action': 'refer_user', 'region': 10, 'label': '向远端推送 git push'}),
]


def run(cmd):
    r = subprocess.run(['node', MJS], input=cmd, capture_output=True, text=True, timeout=20)
    return r.returncode, r.stdout.strip()


def main():
    fails = []
    for c in CASES:
        rc, out = run(c['cmd'])
        tag = c['desc'] + ' | ' + repr(c['cmd'])
        if rc != 0:
            fails.append((tag, 'returncode=%d' % rc, 'stdout=%r' % out))
            continue
        try:
            o = json.loads(out)
        except Exception:
            fails.append((tag, 'stdout not json', out))
            continue
        if not isinstance(o, dict) or 'action' not in o:
            fails.append((tag, 'missing action', out))
            continue
        for k, v in c['fields'].items():
            if o.get(k) != v:
                fails.append((tag, '%s=%r' % (k, v), '%s=%r' % (k, o.get(k))))
        if c.get('allow') and 'text' in o:
            fails.append((tag, 'no text key on allow', 'text=%r' % o.get('text')))
    total = len(CASES)
    if fails:
        print('FAIL %d/%d' % (len(fails), total))
        for tag, want, got in fails:
            print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
        sys.exit(1)
    print('PASS all %d cases (region 03: 树提取)' % total)


if __name__ == '__main__':
    main()