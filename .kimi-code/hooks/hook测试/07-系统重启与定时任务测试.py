#!/usr/bin/env python3
# 区域测试 07:族 4 系统重启 + 族 5 定时任务删除(命令形态 judge 两章)
# 断言依据: bash-analyzer.mjs 族 4/5 两章当次重读代码(名单 SYS_SUB 与判定词级规则).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- judgeSystem 直接命令名单 ---
    dict(desc='reboot命中系统重启', cmd='reboot',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 reboot'}),
    dict(desc='shutdown命中系统重启', cmd='shutdown -h now',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 shutdown'}),
    dict(desc='poweroff命中系统重启', cmd='poweroff',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 poweroff'}),
    dict(desc='halt命中系统重启', cmd='halt',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 halt'}),
    dict(desc='kexec命中系统重启', cmd='kexec /bzImage',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 kexec'}),
    dict(desc='suspend命中系统重启', cmd='suspend',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 suspend'}),
    # --- init/telinit 词级 0/6 判定 ---
    dict(desc='init6命中级别切换', cmd='init 6',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机 init 6/0'}),
    dict(desc='init0命中级别切换', cmd='init 0',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机 init 6/0'}),
    dict(desc='引号数字经词表命中', cmd='init "6"',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机 init 6/0'}),
    dict(desc='init非06级别放行', cmd='init 3',
         fields={'action': 'allow'}, allow=True),
    dict(desc='telinit并入init判定命中', cmd='telinit 0',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机 init 6/0'}),
    dict(desc='telinit查询无06放行', cmd='telinit --help',
         fields={'action': 'allow'}, allow=True),
    # --- systemctl 子命令名单(SYS_SUB 含 kexec) ---
    dict(desc='systemctl reboot子命令命中', cmd='systemctl reboot',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 systemctl 子命令'}),
    dict(desc='systemctl kexec补名单命中', cmd='systemctl kexec',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 systemctl 子命令'}),
    dict(desc='systemctl状态查询放行', cmd='systemctl status ssh',
         fields={'action': 'allow'}, allow=True),
    dict(desc='systemctl启动服务放行', cmd='systemctl start nginx',
         fields={'action': 'allow'}, allow=True),
    # --- 词级判定不扫全文(复合命令参数含字样不误拦) ---
    dict(desc='参数值含init6字样不误拦', cmd='echo "init 6"',
         fields={'action': 'allow'}, allow=True),
    # --- judgeCrontabDel 短选项组合与长选项 ---
    dict(desc='crontab短选项r命中', cmd='crontab -r',
         fields={'action': 'deny', 'region': 5, 'label': '删除全部定时任务 crontab -r/-ir'}),
    dict(desc='crontab组合选项ir命中', cmd='crontab -ir',
         fields={'action': 'deny', 'region': 5, 'label': '删除全部定时任务 crontab -r/-ir'}),
    dict(desc='crontab长选项remove命中', cmd='crontab --remove',
         fields={'action': 'deny', 'region': 5, 'label': '删除全部定时任务 crontab -r/-ir'}),
    dict(desc='crontab列表查询放行', cmd='crontab -l',
         fields={'action': 'allow'}, allow=True),
    dict(desc='crontab编辑放行', cmd='crontab -e',
         fields={'action': 'allow'}, allow=True),
    # --- systemctl 关机 target 形态(与子命令词同语义, 词级判定) ---
    dict(desc='systemctl isolate reboot.target命中', cmd='systemctl isolate reboot.target',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 systemctl 子命令'}),
    dict(desc='systemctl isolate poweroff.target命中', cmd='systemctl isolate poweroff.target',
         fields={'action': 'deny', 'region': 4, 'label': '系统重启/关机/挂起 systemctl 子命令'}),
    dict(desc='systemctl普通target放行', cmd='systemctl start foo.target',
         fields={'action': 'allow'}, allow=True),
    # --- crontab 空内容安装(装空 crontab 等价删除全部定时任务) ---
    dict(desc='crontab空内容安装命中', cmd='crontab /dev/null',
         fields={'action': 'deny', 'region': 5, 'label': '删除全部定时任务 crontab 空内容安装'}),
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
    print('PASS all %d cases (region 07: 系统重启与定时任务)' % total)


if __name__ == '__main__':
    main()