#!/usr/bin/env python3
# 区域测试 04:参数工具(判定层 textOf / wordTexts / isDevNull / ddTargetClass / lastDdTarget
#   / extractNums / extractOptionNums / optionWordsBeforeDashDash / isBelowThreshold)
# 断言依据: bash-analyzer.mjs 参数工具区域当次重读代码(阈值与名单当行值).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- wordTexts 动态参数: 拼接原样给出, 精确豁免不命中(宁拦勿放) ---
    dict(desc='拼接动态参数不产生豁免效果', cmd='git push --dry-ru$X',
         fields={'action': 'refer_user', 'region': 10, 'label': '向远端推送 git push'}),
    # --- isDevNull 豁免名单 ---
    dict(desc='tee到devstdout属空设备豁免', cmd='echo hi | tee /dev/stdout',
         fields={'action': 'allow'}, allow=True),
    dict(desc='tee到devfd数字属空设备豁免', cmd='echo hi | tee /dev/fd/1',
         fields={'action': 'allow'}, allow=True),
    # --- lastDdTarget(收口函数): 分类互斥与取最后 of= 项(dd 重复赋值最后一项生效) ---
    dict(desc='dd块设备目标归存储拦截', cmd='dd if=/dev/zero of=/dev/sda1',
         fields={'action': 'deny', 'region': 8, 'label': '向块设备写入 dd of=/dev/'}),
    dict(desc='dd普通文件目标归写入纪律', cmd='dd if=/dev/zero of=/tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'dd of= 写文件', 'kind': 'write'}),
    dict(desc='dd的of空格形态取后一词为目标', cmd='dd of= /tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'dd of= 写文件'}),
    dict(desc='dd后置普通文件目标生效', cmd='dd of=/dev/null of=/tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'dd of= 写文件'}),
    dict(desc='dd无of目标放行', cmd='dd if=/dev/zero',
         fields={'action': 'allow'}, allow=True),
    # --- extractNums 双路径与一致性(同语义同结论) ---
    dict(desc='number简写路径', cmd='head -5 f',
         fields={'action': 'discipline', 'region': 13, 'label': 'head -5 截断'}),
    dict(desc='word粘连路径与number同结论', cmd='head -n5 f',
         fields={'action': 'discipline', 'region': 13, 'label': 'head -5 截断'}),
    dict(desc='等号粘连路径与number同结论', cmd='head --lines=5 f',
         fields={'action': 'discipline', 'region': 13, 'label': 'head -5 截断'}),
    dict(desc='无数字参数走noNumber形态', cmd='head f',
         fields={'action': 'discipline', 'region': 13, 'label': 'head 无数字参数'}),
    # --- 阈值边界(isBelowThreshold 单一来源) ---
    dict(desc='阈值下界299拦截', cmd='head -299 f',
         fields={'action': 'discipline', 'region': 13, 'label': 'head -299 截断'}),
    dict(desc='阈值本数300放行', cmd='head -300 f',
         fields={'action': 'allow'}, allow=True),
    dict(desc='管道gitlog场景40条按50阈值拦截', cmd='git log | head -40',
         fields={'action': 'discipline', 'region': 13, 'label': 'head -40 截断'}),
    dict(desc='管道gitlog场景60条按50阈值放行', cmd='git log | head -60',
         fields={'action': 'allow'}, allow=True),
    # --- extractOptionNums: 粘连/等号/前驱/引号前驱/非截断选项不收 ---
    dict(desc='grep -m粘连形态命中截断', cmd='grep -m5 foo f',
         fields={'action': 'discipline', 'region': 13,
                 'label': 'grep/rg -m 匹配数截断', 'reason': '证据筛选'}),
    dict(desc='grep --max-count等号形态命中截断', cmd='grep --max-count=5 foo f',
         fields={'action': 'discipline', 'region': 13, 'label': 'grep/rg -m 匹配数截断'}),
    dict(desc='引号前驱选项去引号后取值命中', cmd='grep "-m" 5 foo f',
         fields={'action': 'discipline', 'region': 13, 'label': 'grep/rg -m 匹配数截断'}),
    dict(desc='非截断语义选项的数字不参与判定', cmd='grep -A 5 foo f',
         fields={'action': 'allow'}, allow=True),
    dict(desc='git log短简写在允许简写下命中', cmd='git log -n 20',
         fields={'action': 'discipline', 'region': 13, 'label': 'git log 条数限制 少于 50 条'}),
    # --- optionWordsBeforeDashDash: 终止符与引号选项 ---
    dict(desc='mv带n选项豁免放行', cmd='mv -n a b',
         fields={'action': 'allow'}, allow=True),
    dict(desc='引号选项经词表去引号命中豁免', cmd='mv "-n" a b',
         fields={'action': 'allow'}, allow=True),
    dict(desc='终止符后的n是文件名不豁免', cmd='mv -- -n a',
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
    print('PASS all %d cases (region 04: 参数工具)' % total)


if __name__ == '__main__':
    main()