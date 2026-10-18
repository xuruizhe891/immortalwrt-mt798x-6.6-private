#!/usr/bin/env python3
# 区域测试 06:族 1 提权 + 族 2 远程 + 族 15 安装(命令形态 judge 三章)
# 断言依据: bash-analyzer.mjs 族 1/2/15 三章当次重读代码(名单与裁决注释).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- 族 1 PRIV 四名单词 ---
    dict(desc='sudo提权转交用户', cmd='sudo ls',
         fields={'action': 'refer_user', 'region': 1, 'label': '提权操作 sudo'}),
    dict(desc='su提权转交用户', cmd='su -c whoami',
         fields={'action': 'refer_user', 'region': 1, 'label': '提权操作 su'}),
    dict(desc='pkexec提权转交用户', cmd='pkexec ls',
         fields={'action': 'refer_user', 'region': 1, 'label': '提权操作 pkexec'}),
    dict(desc='doas提权转交用户', cmd='doas ls',
         fields={'action': 'refer_user', 'region': 1, 'label': '提权操作 doas'}),
    # --- 族 2 REMOTE 两名单词与外发放行裁决 ---
    dict(desc='ssh远程转交用户', cmd='ssh host ls',
         fields={'action': 'refer_user', 'region': 2, 'label': '远程连接/传输 ssh'}),
    dict(desc='scp传输转交用户', cmd='scp a host:b',
         fields={'action': 'refer_user', 'region': 2, 'label': '远程连接/传输 scp'}),
    dict(desc='curl单命令外发放行裁决', cmd='curl http://x',
         fields={'action': 'allow'}, allow=True),
    dict(desc='wget单命令外发放行裁决', cmd='wget http://x',
         fields={'action': 'allow'}, allow=True),
    # --- 族 15 APT 不解析子命令 ---
    dict(desc='apt安装转交用户', cmd='apt install vim',
         fields={'action': 'refer_user', 'region': 15, 'label': '安装软件 apt 询问'}),
    dict(desc='apt移除同样转交不解析子命令', cmd='apt remove vim',
         fields={'action': 'refer_user', 'region': 15, 'label': '安装软件 apt 询问'}),
    dict(desc='pip安装按裁决放行', cmd='pip install requests',
         fields={'action': 'allow'}, allow=True),
    dict(desc='npm安装按裁决放行', cmd='npm install x',
         fields={'action': 'allow'}, allow=True),
    # --- 名单边界现状(apt-get 不在名单, 是否纳入属裁决变更待用户定) ---
    dict(desc='apt-get当前不在名单按现状放行', cmd='apt-get install vim',
         fields={'action': 'allow'}, allow=True),
    # --- DEFAULT 分派不误伤普通命令 ---
    dict(desc='非名单普通命令走默认分派放行', cmd='bat ls',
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
    print('PASS all %d cases (region 06: 提权远程安装)' % total)


if __name__ == '__main__':
    main()