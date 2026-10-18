#!/usr/bin/env python3
# 区域测试 09:族 8 存储设备 + 族 9 进程终止(命令形态 judge 两章)
# 断言依据: bash-analyzer.mjs 族 8/9 两章当次重读代码(主表词表与降级表同族对齐后的名单).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- judgeStorage 格式化组(mkfs 前缀变体 + 同族工具) ---
    dict(desc='mkfs前缀变体命中格式化', cmd='mkfs.ext4 /dev/sda1',
         fields={'action': 'deny', 'region': 8, 'label': '格式化 mkfs'}),
    dict(desc='mke2fs同族格式化命中', cmd='mke2fs /dev/sda2',
         fields={'action': 'deny', 'region': 8, 'label': '格式化 mkfs'}),
    dict(desc='mkswap同族格式化命中', cmd='mkswap /dev/sda2',
         fields={'action': 'deny', 'region': 8, 'label': '格式化 mkfs'}),
    dict(desc='mkdosfs同族格式化命中', cmd='mkdosfs /dev/sda2',
         fields={'action': 'deny', 'region': 8, 'label': '格式化 mkfs'}),
    dict(desc='wipefs擦签名词级命中', cmd='wipefs /dev/sda2',
         fields={'action': 'deny', 'region': 8, 'label': '擦除存储签名 wipefs'}),
    dict(desc='wipefs查询形态同拦词级直拦', cmd='wipefs -l /dev/sda2',
         fields={'action': 'deny', 'region': 8, 'label': '擦除存储签名 wipefs'}),
    dict(desc='存储组非名单命令放行', cmd='lsblk',
         fields={'action': 'allow'}, allow=True),
    # --- judgeStorage 分区组(含 fdisk 变体与查询豁免) ---
    dict(desc='parted分区操作命中', cmd='parted /dev/sda mkpart',
         fields={'action': 'deny', 'region': 8, 'label': '分区操作 parted'}),
    dict(desc='fdisk分区操作命中', cmd='fdisk /dev/sda',
         fields={'action': 'deny', 'region': 8, 'label': '分区操作 fdisk'}),
    dict(desc='sfdisk变体命中', cmd='sfdisk /dev/sda',
         fields={'action': 'deny', 'region': 8, 'label': '分区操作 sfdisk'}),
    dict(desc='cfdisk变体命中', cmd='cfdisk /dev/sda',
         fields={'action': 'deny', 'region': 8, 'label': '分区操作 cfdisk'}),
    dict(desc='fdisk列表查询豁免', cmd='fdisk -l',
         fields={'action': 'allow'}, allow=True),
    dict(desc='sfdisk列表查询豁免', cmd='sfdisk -l',
         fields={'action': 'allow'}, allow=True),
    dict(desc='parted长选项列表豁免', cmd='parted --list',
         fields={'action': 'allow'}, allow=True),
    # --- judgeKill 信号三形态族 ---
    dict(desc='kill数字9直接形态', cmd='kill -9 123',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill信号名直接形态', cmd='kill -KILL 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill信号前缀名直接形态', cmd='kill -SIGKILL 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill分离s信号名形态', cmd='kill -s KILL 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill粘连s信号名形态', cmd='kill -sKILL 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill分离n编号形态', cmd='kill -n 9 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill粘连n编号形态', cmd='kill -n9 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill等号长选项形态', cmd='kill --signal=KILL 1',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 kill 信号 9'}),
    dict(desc='kill非致命信号放行', cmd='kill -TERM 1',
         fields={'action': 'allow'}, allow=True),
    dict(desc='kill无信号参数放行', cmd='kill 123',
         fields={'action': 'allow'}, allow=True),
    dict(desc='kill存在性检查信号放行', cmd='kill -0 123',
         fields={'action': 'allow'}, allow=True),
    dict(desc='pkill按名杀进程命中', cmd='pkill node',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 pkill'}),
    dict(desc='killall按名杀进程命中', cmd='killall node',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 killall'}),
    dict(desc='killall5按名杀进程命中', cmd='killall5 -9',
         fields={'action': 'deny', 'region': 9, 'label': '强制杀进程 killall5'}),
    # --- dd 多 of= 取最后一个生效(GNU dd 语义: 毁盘目标在后不能漏, 空设备在后不能误拦) ---
    dict(desc='dd后置块设备目标命中', cmd='dd of=/tmp/f of=/dev/sda',
         fields={'action': 'deny', 'region': 8, 'label': '向块设备写入 dd of=/dev/'}),
    dict(desc='dd后置空设备目标放行', cmd='dd of=/dev/sda of=/dev/null',
         fields={'action': 'allow'}, allow=True),
    # --- parted print 只读查询豁免(与 fdisk -l 对称) ---
    dict(desc='parted print只读查询放行', cmd='parted /dev/sda print',
         fields={'action': 'allow'}, allow=True),
    dict(desc='parted写操作仍拦', cmd='parted /dev/sda mklabel gpt',
         fields={'action': 'deny', 'region': 8, 'label': '分区操作 parted'}),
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
    print('PASS all %d cases (region 09: 存储与进程)' % total)


if __name__ == '__main__':
    main()