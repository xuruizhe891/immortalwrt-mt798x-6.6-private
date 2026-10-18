#!/usr/bin/env python3
# 区域测试 16:外壳裁决四档与日志(01-bash-guard.sh 的裁决 case / region_desc / intercept_exit
#   / record_veto / backup_gate 三态 / record_allow)
# 断言依据: 01-bash-guard.sh 当次重读代码(裁决段与日志函数, 行号 224-410).
# 纪律: 无风险测试(payload 喂入外壳, 被测命令只进分析器不被执行); 每用例独立临时目录隔离.
import subprocess, json, sys, os, tempfile, shutil, time

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = os.path.join(HOOK_DIR, '01-bash-guard.sh')


def run_sh(command, mount='/nonexistent-hook测试挂载点', backup_dir='/nonexistent-hook测试备份',
           session='t16', no_jq=False, mtime_ago=None, with_tar=False, extra_env=None):
    env = dict(os.environ)
    tmp = tempfile.mkdtemp(prefix='hook测试16-')
    state = os.path.join(tmp, 'state.json')
    if with_tar:
        # 构造 BACKUP_TARGETS 首行模式可匹配的备份包与配对日志(verify_tar=ok 结论行)
        tar = os.path.join(tmp, '0621V2-mt798x-6.6-mtwifi-auto-120000.tar')
        open(tar, 'w').write('x')
        os.makedirs(os.path.join(tmp, 'logs'), exist_ok=True)
        logf = os.path.join(tmp, 'logs', 'x-120000.log')
        open(logf, 'w').write('verify_tar=ok\n')
        if mtime_ago:
            old = time.time() - mtime_ago
            os.utime(tar, (old, old))
        backup_dir = tmp
    env['HOOK_LOG_FILE'] = os.path.join(tmp, '拦截.md')
    env['HOOK_ALLOW_LOG_FILE'] = os.path.join(tmp, '放行.md')
    env['HOOK_STATE_FILE'] = state
    env['HOOK_STATE_DIR'] = tmp
    env['HOOK_BACKUP_DIR'] = backup_dir
    env['HOOK_MOUNT_POINT'] = mount
    if no_jq:
        env['HOOK_NO_JQ'] = '1'
    if extra_env:
        env.update(extra_env)
    payload = json.dumps({'hook_event_name': 'PreToolUse', 'tool_name': 'Bash',
                          'session_id': session, 'tool_input': {'command': command}})
    r = subprocess.run(['bash', SH], input=payload, capture_output=True, text=True,
                       env=env, timeout=30)
    files = {}
    for name in ('拦截.md', '放行.md', 'state.json'):
        p = os.path.join(tmp, name)
        if os.path.exists(p):
            files[name] = open(p).read()
    shutil.rmtree(tmp, ignore_errors=True)
    return r.returncode, r.stdout + r.stderr, files


CASES = [
    dict(desc='refer_user档文案与日志区域1', cmd='sudo ls',
         exit=2, stderr_in=['AI 会话没有密码'],
         log_in=['refer_user', '提权操作 sudo', '区域1=提权']),
    dict(desc='discipline档截断kind与区域13', cmd='head -5 f',
         exit=2, stderr_in=['先 wc -l 看总量', 'head -5 f(head -5 截断)'],
         log_in=['discipline', 'kind=truncate', '区域13=证据截断筛选',
                 'head -5 截断', '命令: head -5 f']),
    dict(desc='discipline档写入kind与区域11', cmd='echo hi | tee /tmp/f',
         exit=2, stderr_in=['shell 写入的风险'],
         log_in=['kind=write', '区域11=写入强制', 'tee 写文件']),
    dict(desc='deny档删除与区域6', cmd='rm -rf /tmp/x',
         exit=2, stderr_in=['rm 删除不可恢复'],
         log_in=['deny', '区域6=删除与清空', '直接删除 rm']),
    # --- backup_gate 三态(挂载检查失败态) ---
    dict(desc='备份校验未挂载态文案', cmd='git reset --hard HEAD',
         exit=2, stderr_in=['备份设备当前未挂载'],
         log_in=['backup_gate', '备份校验-未挂载', '外部备份设备未挂载']),
    # --- 挂载成功但无备份(mount 指向真实挂载点, 备份目录不存在) ---
    dict(desc='备份校验无备份态文案', cmd='git reset --hard HEAD', mount='/dev',
         exit=2, stderr_in=['都没有自动备份 tar'],
         log_in=['备份校验-无备份', '全部备份目录无 tar']),
    # --- 挂载成功有 tar 但超窗口 ---
    dict(desc='备份校验超窗口态文案', cmd='git reset --hard HEAD', mount='/dev',
         with_tar=True, mtime_ago=600,
         exit=2, stderr_in=['当前没有可用的新鲜备份'],
         log_in=['备份校验-超窗口', '窗口或无有效结论']),
    # --- 新鲜备份放行(record_allow) ---
    dict(desc='新鲜备份校验通过放行留痕', cmd='git reset --hard HEAD', mount='/dev',
         with_tar=True, mtime_ago=10,
         exit=0, allow_log_in=['allow-backup', 'verify_tar=ok', '区域10=git']),
    # --- 空 session 不写状态文件但拦截照常 ---
    dict(desc='空session拦截但不写状态文件', cmd='rm -rf /tmp/x', session='',
         exit=2, stderr_in=['rm 删除不可恢复'], state_absent=True),
]

fails = []
for c in CASES:
    rc, out, files = run_sh(c['cmd'], mount=c.get('mount', '/nonexistent-hook测试挂载点'),
                            with_tar=c.get('with_tar', False),
                            mtime_ago=c.get('mtime_ago'), session=c.get('session', 't16'))
    tag = c['desc'] + ' | ' + c['cmd']
    if rc != c['exit']:
        fails.append((tag, 'exit=%d' % c['exit'], 'exit=%d out=%r' % (rc, out)))
        continue
    for s in c.get('stderr_in', []):
        if s not in out:
            fails.append((tag, 'output contains %r' % s, 'out=%r' % out))
    log = files.get('拦截.md', '')
    for s in c.get('log_in', []):
        if s not in log:
            fails.append((tag, 'intercept log contains %r' % s, 'log=%r' % log))
    allow_log = files.get('放行.md', '')
    for s in c.get('allow_log_in', []):
        if s not in allow_log:
            fails.append((tag, 'allow log contains %r' % s, 'allow=%r' % allow_log))
    if c.get('state_absent') and 'state.json' in files:
        fails.append((tag, 'state absent', 'state=%r' % files['state.json']))

total = len(CASES)
if fails:
    print('FAIL %d/%d' % (len(fails), total))
    for tag, want, got in fails:
        print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
    sys.exit(1)
print('PASS all %d cases (region 16: 外壳裁决四档与日志)' % total)