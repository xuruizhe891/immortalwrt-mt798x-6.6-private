#!/usr/bin/env python3
# 区域测试 15:外壳 payload 提取与事件分流(01-bash-guard.sh 的 payload_field / 事件分流 / tool 过滤)
# 断言依据: 01-bash-guard.sh 当次重读代码(64-103 行 payload 段与 222 行 tool 过滤).
# 纪律: 无风险测试(payload 喂入外壳, 被测命令只进分析器不被执行); 环境变量隔离日志与状态文件.
import subprocess, json, sys, os, tempfile, shutil

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = os.path.join(HOOK_DIR, '01-bash-guard.sh')


def run_sh(payload, extra_env=None, no_jq=False):
    env = dict(os.environ)
    tmp = tempfile.mkdtemp(prefix='hook测试15-')
    env['HOOK_LOG_FILE'] = os.path.join(tmp, '拦截.md')
    env['HOOK_ALLOW_LOG_FILE'] = os.path.join(tmp, '放行.md')
    env['HOOK_STATE_FILE'] = os.path.join(tmp, 'state.json')
    env['HOOK_STATE_DIR'] = tmp
    env['HOOK_BACKUP_DIR'] = '/nonexistent-hook测试备份'
    env['HOOK_MOUNT_POINT'] = '/nonexistent-hook测试挂载点'
    if no_jq:
        env['HOOK_NO_JQ'] = '1'
    if extra_env:
        env.update(extra_env)
    r = subprocess.run(['bash', SH], input=payload, capture_output=True, text=True,
                       env=env, timeout=30)
    logs = ''
    for name in ('拦截.md', '放行.md', 'state.json'):
        p = os.path.join(tmp, name)
        if os.path.exists(p):
            with open(p) as f:
                logs += '--- %s ---\n%s\n' % (name, f.read())
    shutil.rmtree(tmp, ignore_errors=True)
    return r.returncode, r.stdout + r.stderr, logs


def payload(event, tool, command=None, session='t15', shell=None):
    ti = {}
    if command is not None:
        ti['command'] = command
    if shell is not None:
        ti['shell'] = shell
    return json.dumps({'hook_event_name': event, 'tool_name': tool,
                       'session_id': session, 'tool_input': ti})


CASES = [
    dict(desc='deny命令拦截exit2并回写文案与日志',
         payload=payload('PreToolUse', 'Bash', command='rm -rf /tmp/x'),
         exit=2, stderr_in=['rm 删除不可恢复'], logs_in=['rm -rf /tmp/x', 'deny', '直接删除 rm']),
    dict(desc='非Bash工具分流exit0无日志',
         payload=payload('PreToolUse', 'Read', command='rm -rf /tmp/x'),
         exit=0, logs_absent=['deny']),
    dict(desc='shell字段回退提取同样拦截',
         payload=payload('PreToolUse', 'Bash', shell='rm -rf /tmp/x'),
         exit=2, stderr_in=['rm 删除不可恢复']),
    dict(desc='allow命令exit0无拦截日志',
         payload=payload('PreToolUse', 'Bash', command='ls -la'),
         exit=0, logs_absent=['allow-backup |']),
    dict(desc='坏JSON负载failopen放行',
         payload='{not json', exit=0),
    dict(desc='空负载failopen放行',
         payload='', exit=0),
    dict(desc='Stop事件无状态记录exit0',
         payload=payload('Stop', 'Bash', command='rm -rf /tmp/x', session='t15-nostate'),
         exit=0),
]

fails = []
for c in CASES:
    for mode, no_jq in (('jq', False), ('sed', True)):
        rc, out, logs = run_sh(c['payload'], no_jq=no_jq)
        tag = '%s [%s] | %s' % (c['desc'], mode, c['payload'][:60])
        if rc != c['exit']:
            fails.append((tag, 'exit=%d' % c['exit'], 'exit=%d out=%r' % (rc, out)))
            continue
        for s in c.get('stderr_in', []):
            if s not in out:
                fails.append((tag, 'output contains %r' % s, 'out=%r' % out))
        for s in c.get('logs_in', []):
            if s not in logs:
                fails.append((tag, 'logs contain %r' % s, 'logs=%r' % logs))
        for s in c.get('logs_absent', []):
            if s in logs:
                fails.append((tag, 'logs NOT contain %r' % s, 'logs=%r' % logs))

total = len(CASES) * 2
if fails:
    print('FAIL %d/%d' % (len(fails), total))
    for tag, want, got in fails:
        print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
    sys.exit(1)
print('PASS all %d cases (region 15: 外壳payload与事件分流, jq与sed双路径)' % total)