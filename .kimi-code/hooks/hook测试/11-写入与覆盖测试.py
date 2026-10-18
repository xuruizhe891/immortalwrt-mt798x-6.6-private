#!/usr/bin/env python3
# 区域测试 11:族 11 写入强制 + 族 12 覆盖清空(命令形态 judge 与跨命令 stage)
# 断言依据: bash-analyzer.mjs 族 11/12 两章当次重读代码(WRITE_CMDS 名单/裸重定向/rsync 触发集).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- judgeWrite tee 豁免与拦截 ---
    dict(desc='tee写文件拦', cmd='echo hi | tee /tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'tee 写文件', 'kind': 'write'}),
    dict(desc='tee纯透传豁免', cmd='echo hi | tee /dev/null',
         fields={'action': 'allow'}, allow=True),
    dict(desc='tee追加选项带文件目标拦', cmd='echo hi | tee -a /tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'tee 写文件'}),
    # --- WRITE_CMDS 重定向写入(devnull 豁免与名单词) ---
    dict(desc='printf追加重定向写拦', cmd='printf x >> /tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'printf 重定向写入'}),
    dict(desc='sort输出到文件拦', cmd='sort /tmp/a > /tmp/b',
         fields={'action': 'discipline', 'region': 11, 'label': 'sort 重定向写入'}),
    dict(desc='名单词写空设备豁免', cmd='cat /tmp/a > /dev/null',
         fields={'action': 'allow'}, allow=True),
    # --- perl 判定(双挂: 原地修改 discipline 与内联 deny 并存时桶序 deny 赢) ---
    dict(desc='perl带内联e时deny档优先于原地修改', cmd="perl -pi -e 's/a/b/' /tmp/f",
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 perl'}),
    dict(desc='perl仅原地修改不带内联时discipline展示', cmd='perl -i -p script.pl',
         fields={'action': 'discipline', 'region': 11, 'label': 'perl 原地修改 -i'}),
    dict(desc='perl粘连i后缀仅原地修改拦', cmd='perl -i.bak -p script.pl',
         fields={'action': 'discipline', 'region': 11, 'label': 'perl 原地修改 -i'}),
    dict(desc='perl大写I目录选项不误拦仅内联判', cmd="perl -I/tmp/lib -pe 's/a/b/' f",
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 perl'}),
    dict(desc='perl语法检查不拦', cmd='perl -c script.pl',
         fields={'action': 'allow'}, allow=True),
    # --- judgeNestedWrite 嵌套容器内写入(label 归内层) ---
    dict(desc='进程替换内层写入归内层命令', cmd='cat <(ls > /tmp/y) > /dev/null',
         fields={'action': 'discipline', 'region': 11, 'label': 'ls 重定向写入'}),
    dict(desc='外层tee与内层sort同桶双命中拼接展示', cmd='tee <(sort > /tmp/y) > /dev/null',
         fields={'action': 'discipline', 'region': 11,
                 'label': 'tee 写文件; sort 重定向写入'}),
    dict(desc='嵌套内写空设备豁免', cmd='cat <(ls > /dev/null) > /tmp/out',
         fields={'action': 'discipline', 'region': 11, 'label': 'cat 重定向写入'}),
    # --- judgeBareRedirect 裸重定向(无命令与空命令两形) ---
    dict(desc='段首裸重定向清空拦', cmd='> /tmp/f',
         fields={'action': 'backup_gate', 'region': 12, 'label': '裸重定向清空 > file'}),
    dict(desc='冒号空命令重定向拦', cmd=': > /tmp/f',
         fields={'action': 'backup_gate', 'region': 12, 'label': '裸重定向清空 : > file'}),
    dict(desc='true空命令重定向拦', cmd='true > /tmp/f',
         fields={'action': 'backup_gate', 'region': 12, 'label': '裸重定向清空 true > file'}),
    dict(desc='false空命令重定向拦', cmd='false > /tmp/f',
         fields={'action': 'backup_gate', 'region': 12, 'label': '裸重定向清空 false > file'}),
    dict(desc='裸读方向重定向不清空放行', cmd='< /tmp/x',
         fields={'action': 'allow'}, allow=True),
    dict(desc='有命令的重定向走写入族不走裸形态', cmd='echo hi > /tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'echo 重定向写入'}),
    # --- judgeRsync 触发集合与豁免 ---
    dict(desc='rsync删除同步拦', cmd='rsync --delete a/ b/',
         fields={'action': 'backup_gate', 'region': 12, 'label': 'rsync 删除同步 --delete 族'}),
    dict(desc='rsync演练豁免放行', cmd='rsync --dry-run --delete a/ b/',
         fields={'action': 'allow'}, allow=True),
    dict(desc='rsync短形态演练组合豁免', cmd='rsync -an --delete a/ b/',
         fields={'action': 'allow'}, allow=True),
    dict(desc='rsync删除别名拦', cmd='rsync --del a/ b/',
         fields={'action': 'backup_gate', 'region': 12, 'label': 'rsync 删除同步 --delete 族'}),
    dict(desc='rsync发送端删源拦', cmd='rsync --remove-source-files a/ b/',
         fields={'action': 'backup_gate', 'region': 12, 'label': 'rsync 删除同步 --delete 族'}),
    dict(desc='rsync删除前置变体拦', cmd='rsync --delete-before a/ b/',
         fields={'action': 'backup_gate', 'region': 12, 'label': 'rsync 删除同步 --delete 族'}),
    dict(desc='rsync强制修饰不在触发集放行', cmd='rsync --force a/ b/',
         fields={'action': 'allow'}, allow=True),
    dict(desc='rsync普通同步放行', cmd='rsync -r a/ b/',
         fields={'action': 'allow'}, allow=True),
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
    print('PASS all %d cases (region 11: 写入与覆盖)' % total)


if __name__ == '__main__':
    main()