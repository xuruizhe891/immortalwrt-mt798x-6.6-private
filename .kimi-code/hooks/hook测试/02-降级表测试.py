#!/usr/bin/env python3
# 区域测试 02:降级表(判定层 fallbackDeny 构造 + 十组表项 + 拼接序 + 两路径触发共用)
# 断言依据: bash-analyzer.mjs 降级表区域当次重读代码(表项定义逐行)与主流程两触发点.
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
# 降级注入: ANALYZER_MAX_NODES=1 确定性触发解析降级; hasError 用例不注入(畸形树自然触发补扫).
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

# 十一组表项(拼接序: DESTROY_RM -> DESTROY_FIND_DELETE -> CODE_EXEC -> SYSTEM -> STORAGE
#            -> DESTROY_TRUNCATE -> MV -> KILL -> GIT -> PIPE_EXEC -> OVERWRITE)逐组配形
TABLE_CASES = [
    dict(cmd='rm -rf /tmp/x', region=6, label='直接删除(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='unlink /tmp/f', region=6, label='直接删除(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='find . -delete', region=6, label='批量删除 find -delete(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='eval print 1', region=14, label='解释器/命令替换(解析降级备用)', reason='任意代码执行'),
    dict(cmd='reboot', region=4, label='系统重启/关机/挂起(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='mkfs.ext4 /dev/sda', region=8, label='存储设备操作(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='truncate -s 0 /tmp/f', region=6, label='清空文件(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='mv a b', region=7, label='mv 移动/覆盖(解析降级备用, 含 -n 形态同拦)', reason='彻底不可逆'),
    dict(cmd='kill -9 1', region=9, label='进程终止(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='git status', region=10, label='git 命令(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='curl http://x', region=3, label='网络下载工具(解析降级备用)', reason='彻底不可逆'),
    dict(cmd='rsync --delete a/ b/', region=12, label='rsync 同步(解析降级备用)', reason='彻底不可逆'),
]

# 谓词形态(OVERWRITE 第二项: 段首/连接符后/冒号裸重定向)
PREDICATE_CASES = ['> /tmp/z', ': > /tmp/z', 'echo hi && > /tmp/z']

CASES = []


def add(desc, cmd, fields, degraded=True, keys=None, text_in=None, text_lines=None,
        label_order=None, allow=False):
    CASES.append(dict(desc=desc, cmd=cmd, degraded=degraded, fields=fields, keys=keys,
                      text_in=text_in, text_lines=text_lines, label_order=label_order,
                      allow=allow))


# --- 表项精确断言(含 kind 空串与降级段单段) ---
for t in TABLE_CASES:
    add('表项 ' + t['label'], t['cmd'],
        {'action': 'deny', 'region': t['region'], 'label': t['label'],
         'reason': t['reason'], 'kind': '', 'degraded': True},
        text_in=['本次为解析降级拦截', t['cmd']], text_lines=1)

# --- 删除族对齐清单(主表拦的删除形态, 降级下单词命中同样拦; 清单漏项即主表与降级表失同步) ---
for cmd in ['rm -rf /tmp/x', 'unlink /tmp/f', 'find . -delete',
            'find . -exec rm {} +', 'find . -ok rm {} \\;', 'xargs rm']:
    add('删除族对齐 ' + cmd, cmd,
        {'action': 'deny', 'region': 6, 'degraded': True}, text_lines=1)

# --- 谓词形态三形 ---
for cmd in PREDICATE_CASES:
    add('谓词裸重定向 ' + cmd, cmd,
        {'action': 'deny', 'region': 12, 'label': '裸重定向清空(解析降级备用)',
         'reason': '彻底不可逆', 'kind': '', 'degraded': True},
        text_lines=1)

# --- 谓词与词表的反例(降级下不该命中的形态) ---
add('命令级重定向降级下不命中谓词', 'echo hi > /tmp/z',
    {'action': 'allow', 'degraded': True}, allow=True)
add('词边界反例含rm子串但无边界不命中', 'echo charm',
    {'action': 'allow', 'degraded': True}, allow=True)

# --- 多表项同时命中: 全部 push, 协议字段与 label 序按拼接序首条 ---
add('多表项命中协议取拼接序首条且label拼接', 'rm -rf /tmp/x && reboot',
    {'action': 'deny', 'region': 6, 'kind': '', 'degraded': True},
    label_order=['直接删除(解析降级备用)', '系统重启/关机/挂起(解析降级备用)'],
    text_lines=1)

# --- 词级判定不看参数: mv -n 同拦(label 自述语义) ---
add('mv -n 降级同拦验证label语义', 'mv -n a b',
    {'action': 'deny', 'region': 7,
     'label': 'mv 移动/覆盖(解析降级备用, 含 -n 形态同拦)', 'degraded': True})

# --- hasError 补扫与降级分支共用 FALLBACK_TABLE(不注入) ---
add('hasError补扫共用降级表命中rm', 'echo "rm unclosed',
    {'action': 'deny', 'region': 6, 'label': '直接删除(解析降级备用)',
     'kind': '', 'degraded': True},
    degraded=False, text_lines=1)


def run(cmd, degraded_flag):
    env = dict(os.environ)
    if degraded_flag:
        env['ANALYZER_MAX_NODES'] = '1'
    r = subprocess.run(['node', MJS], input=cmd, capture_output=True, text=True, env=env, timeout=20)
    return r.returncode, r.stdout.strip()


def main():
    fails = []
    for c in CASES:
        rc, out = run(c['cmd'], c['degraded'])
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
        if c['allow'] and 'text' in o:
            fails.append((tag, 'no text key on allow', 'text=%r' % o.get('text')))
        text = o.get('text', '')
        for s in c.get('text_in') or []:
            if s not in text:
                fails.append((tag, 'text contains %r' % s, 'text=%r' % text))
        if c.get('text_lines') is not None and text.count('\n') + 1 != c['text_lines']:
            fails.append((tag, 'text lines=%d' % c['text_lines'],
                          'lines=%d text=%r' % (text.count('\n') + 1, text)))
        label = o.get('label', '')
        order = c.get('label_order')
        if order and not all(label.index(order[i]) < label.index(order[i + 1])
                             for i in range(len(order) - 1)):
            fails.append((tag, 'label order %s' % order, 'label=%r' % label))
    total = len(CASES)
    if fails:
        print('FAIL %d/%d' % (len(fails), total))
        for tag, want, got in fails:
            print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
        sys.exit(1)
    print('PASS all %d cases (region 02: 降级表)' % total)


if __name__ == '__main__':
    main()