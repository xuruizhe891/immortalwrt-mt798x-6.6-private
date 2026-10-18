#!/usr/bin/env python3
# 区域测试 08:族 6 删除与清空 + 族 7 移动覆盖(命令形态 judge 两章)
# 断言依据: bash-analyzer.mjs 族 6/7 两章当次重读代码(命令位定位消费与豁免词表).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- judgeDestroy 直接删除与清空 ---
    dict(desc='rm直接删除拦死', cmd='rm -rf /tmp/x',
         fields={'action': 'deny', 'region': 6, 'label': '直接删除 rm'}),
    dict(desc='unlink直接删除拦死', cmd='unlink /tmp/f',
         fields={'action': 'deny', 'region': 6, 'label': '直接删除 unlink'}),
    dict(desc='truncate清空走备份档', cmd='truncate -s 0 /tmp/log',
         fields={'action': 'backup_gate', 'region': 6, 'label': '清空文件 truncate'}),
    # --- find 形态 ---
    dict(desc='find删除选项命中', cmd='find . -delete',
         fields={'action': 'deny', 'region': 6, 'label': '批量删除 find -delete'}),
    dict(desc='find执行rm命中', cmd='find . -exec rm -f {} +',
         fields={'action': 'deny', 'region': 6, 'label': '批量删除 find -exec rm/unlink'}),
    dict(desc='find执行目录形态rm命中', cmd='find . -execdir rm {} +',
         fields={'action': 'deny', 'region': 6, 'label': '批量删除 find -exec rm/unlink'}),
    dict(desc='find执行非删除命令放行', cmd='find . -exec ls {} +',
         fields={'action': 'allow'}, allow=True),
    dict(desc='find执行链剥不动驳回', cmd='find . -exec env {} +',
         fields={'action': 'deny', 'region': 14, 'label': '命令位剥离失败 驳回'}),
    dict(desc='find执行链中命令查询豁免', cmd='find . -exec command -v rm {} +',
         fields={'action': 'allow'}, allow=True),
    dict(desc='find普通选项放行', cmd='find . -type f',
         fields={'action': 'allow'}, allow=True),
    # --- xargs 形态 ---
    dict(desc='xargs接删除命令命中', cmd='xargs rm -f',
         fields={'action': 'deny', 'region': 6, 'label': '批量删除 xargs rm/unlink'}),
    dict(desc='xargs接非删除命令放行', cmd='xargs ls',
         fields={'action': 'allow'}, allow=True),
    dict(desc='xargs无命令位驳回', cmd='xargs',
         fields={'action': 'deny', 'region': 14, 'label': '命令位剥离失败 驳回'}),
    # --- judgeMvForce 豁免词表与路径词 ---
    dict(desc='裸mv按覆盖拦', cmd='mv a b',
         fields={'action': 'backup_gate', 'region': 7, 'label': 'mv 移动/覆盖 不带 -n'}),
    dict(desc='强制选项不豁免', cmd='mv -f a b',
         fields={'action': 'backup_gate', 'region': 7, 'label': 'mv 移动/覆盖 不带 -n'}),
    dict(desc='n短选项豁免放行', cmd='mv -n a b',
         fields={'action': 'allow'}, allow=True),
    dict(desc='no-clobber长选项豁免放行', cmd='mv --no-clobber a b',
         fields={'action': 'allow'}, allow=True),
    dict(desc='组合选项含n豁免放行', cmd='mv -fn a b',
         fields={'action': 'allow'}, allow=True),
    dict(desc='终止符后n是文件名不豁免', cmd='mv -- -n a',
         fields={'action': 'backup_gate', 'region': 7, 'label': 'mv 移动/覆盖 不带 -n'}),
    dict(desc='路径内f子串不构成选项不误豁免', cmd='mv b-f a',
         fields={'action': 'backup_gate', 'region': 7, 'label': 'mv 移动/覆盖 不带 -n'}),
]


def run(cmd):
    r = subprocess.run(['node', MJS], input=cmd, capture_output=True, text=True, timeout=20)
    return r.returncode, r.stdout.strip()


def main():
    fails = []
    for c in CASES:
        rc, out = run(c['cmd'])
        tag = c['desc'] + ' | ' + c['cmd']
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
    print('PASS all %d cases (region 08: 删除与移动)' % total)


if __name__ == '__main__':
    main()