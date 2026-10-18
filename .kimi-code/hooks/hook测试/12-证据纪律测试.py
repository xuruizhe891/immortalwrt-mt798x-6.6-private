#!/usr/bin/env python3
# 区域测试 12:族 13 证据纪律(judgeEvidence 截断筛选与整命令禁用 + judgeFilterCombo 组合筛选)
# 断言依据: bash-analyzer.mjs 族 13 章当次重读代码(阈值常量与 FILTER_TOOLS 名单当行值).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- head/tail 字节与持续跟踪形态 ---
    dict(desc='head字节截断拦', cmd='head -c 10 f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'truncate',
                 'label': 'head -c 字节截断'}),
    dict(desc='head长选项字节截断拦', cmd='head --bytes=10 f',
         fields={'action': 'discipline', 'region': 13, 'label': 'head -c 字节截断'}),
    dict(desc='tail持续跟踪带限拦', cmd='tail -f -n 10 f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'truncate',
                 'label': 'tail -f -n 10 截断'}),
    dict(desc='tail持续跟踪无数字放行', cmd='tail -f',
         fields={'action': 'allow'}, allow=True),
    dict(desc='tail持续跟踪超阈值放行', cmd='tail -f -n 600 f',
         fields={'action': 'allow'}, allow=True),
    dict(desc='head无数字默认截断拦', cmd='head /etc/hosts',
         fields={'action': 'discipline', 'region': 13, 'kind': 'truncate',
                 'label': 'head 无数字参数'}),
    dict(desc='head查询help放行', cmd='head --help',
         fields={'action': 'allow'}, allow=True),
    dict(desc='tail查询version放行', cmd='tail --version',
         fields={'action': 'allow'}, allow=True),
    # --- grep/rg 排除式筛选与精确匹配边界 ---
    dict(desc='grep短选项v排除拦', cmd='grep -v foo f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'filter',
                 'label': 'grep/rg -v 排除式筛选'}),
    dict(desc='grep长选项排除拦', cmd='grep --invert-match foo f',
         fields={'action': 'discipline', 'region': 13, 'label': 'grep/rg -v 排除式筛选'}),
    dict(desc='rg排除式筛选同判定拦', cmd='rg -v pattern',
         fields={'action': 'discipline', 'region': 13, 'label': 'grep/rg -v 排除式筛选'}),
    dict(desc='v带数字粘连不误判排除', cmd='grep -v2 foo f',
         fields={'action': 'allow'}, allow=True),
    dict(desc='grep普通搜索放行', cmd='grep foo f',
         fields={'action': 'allow'}, allow=True),
    # git log 管道下 grep -m 与 head/tail 同阈值分档(统一取值锁定: 同上下文两分支同取值)
    dict(desc='gitlog管道下匹配数达阈值放行', cmd='git log --oneline | grep -m 60 foo',
         fields={'action': 'allow'}, allow=True),
    dict(desc='gitlog管道下匹配数低于阈值拦', cmd='git log --oneline | grep -m 30 foo',
         fields={'action': 'discipline', 'region': 13,
                 'label': 'grep/rg -m 匹配数截断'}),
    # --- cut 字符截断与列选择 ---
    dict(desc='cut字符截断拦', cmd='cut -c1-5 f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'truncate',
                 'label': 'cut -c 字符截断'}),
    dict(desc='cut字段截断拦', cmd='cut -f1 -d: f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'truncate',
                 'label': 'cut -f 字段截断'}),
    # --- awk/sed 整命令禁用(kind disabled) ---
    dict(desc='awk整命令禁用拦', cmd="awk '{print}' f",
         fields={'action': 'discipline', 'region': 13, 'kind': 'disabled',
                 'label': 'awk 整命令禁用'}),
    dict(desc='sed整命令禁用拦', cmd='sed -n 1p f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'disabled',
                 'label': 'sed 整命令禁用'}),
    # --- judgeFilterCombo 阈值与计数范围 ---
    dict(desc='三个工具达阈值组合拦', cmd='grep a f | grep b f | cut -f1 f',
         fields={'action': 'discipline', 'region': 13, 'kind': 'filter',
                 'label': '组合筛选 3 个工具; cut -f 字段截断'}),
    dict(desc='两工具在阈值内放行', cmd='grep a f | grep b f',
         fields={'action': 'allow'}, allow=True),
    dict(desc='排序去重工具不计入组合', cmd='grep a f | sort | uniq',
         fields={'action': 'allow'}, allow=True),
    dict(desc='四工具组合计数如实展示', cmd='grep a f | grep b f | grep c f | grep d f',
         fields={'action': 'discipline', 'region': 13, 'label': '组合筛选 4 个工具'}),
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
    print('PASS all %d cases (region 12: 证据纪律)' % total)


if __name__ == '__main__':
    main()