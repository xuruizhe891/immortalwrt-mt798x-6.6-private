#!/usr/bin/env python3
# 区域测试 18:判定层故障处置(01-bash-guard.sh 崩溃检测/故障留痕/HOOK_CRASH_MODE 两态
#   + crash-notice.sh 提示消费).
# 断言依据: 01-bash-guard.sh 与 crash-notice.sh 当次实现代码.
# 纪律: 无风险测试(被测命令只进分析器不被执行; 故障形态由 HOOK_ANALYZER 注入替代分析器制造);
#   每用例独立临时目录隔离(HOOK_FAULT_LOG_FILE/HOOK_FAULT_NOTIFIED_FILE 等).
import subprocess, json, os, sys, tempfile, shutil

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = os.path.join(HOOK_DIR, '01-bash-guard.sh')
NOTICE = os.path.join(HOOK_DIR, 'crash-notice.sh')


def run_sh(command, fake_analyzer=None, crash_mode=None, session='t18'):
    env = dict(os.environ)
    tmp = tempfile.mkdtemp(prefix='hook测试18-')
    env['HOOK_LOG_FILE'] = os.path.join(tmp, '拦截.md')
    env['HOOK_ALLOW_LOG_FILE'] = os.path.join(tmp, '放行.md')
    env['HOOK_STATE_FILE'] = os.path.join(tmp, 'state.json')
    env['HOOK_STATE_DIR'] = tmp
    env['HOOK_FAULT_LOG_FILE'] = os.path.join(tmp, '故障.md')
    env['HOOK_FAULT_NOTIFIED_FILE'] = os.path.join(tmp, 'notified')
    if fake_analyzer is not None:
        env['HOOK_ANALYZER'] = fake_analyzer
    if crash_mode is not None:
        env['HOOK_CRASH_MODE'] = crash_mode
    payload = json.dumps({'hook_event_name': 'PreToolUse', 'tool_name': 'Bash',
                          'session_id': session, 'tool_input': {'command': command}})
    r = subprocess.run(['bash', SH], input=payload, capture_output=True, text=True,
                       env=env, timeout=30)
    fault = ''
    p = os.path.join(tmp, '故障.md')
    if os.path.exists(p):
        fault = open(p).read()
    out = r.stdout + r.stderr
    shutil.rmtree(tmp, ignore_errors=True)
    return r.returncode, out, fault


def make_fake(tmp, code):
    path = os.path.join(tmp, 'fake-analyzer.js')
    open(path, 'w').write(code)
    return path


def run_notice(fault_lines, notified=None):
    tmp = tempfile.mkdtemp(prefix='hook测试18-提示-')
    fault = os.path.join(tmp, '故障.md')
    open(fault, 'w').write(''.join(fault_lines))
    notified_file = os.path.join(tmp, 'notified')
    if notified is not None:
        open(notified_file, 'w').write(str(notified))
    env = dict(os.environ)
    env['HOOK_FAULT_LOG_FILE'] = fault
    env['HOOK_FAULT_NOTIFIED_FILE'] = notified_file
    r = subprocess.run(['bash', NOTICE], input='', capture_output=True, text=True,
                       env=env, timeout=30)
    new_notified = None
    if os.path.exists(notified_file):
        new_notified = open(notified_file).read()
    shutil.rmtree(tmp, ignore_errors=True)
    return r.returncode, r.stdout + r.stderr, new_notified


fails = []


def check(tag, want, got):
    if want != got:
        fails.append((tag, want, got))


FAKE_CRASH = "process.exit(1)\n"
FAKE_CRASH_ERR = "console.error('fake-crash-marker'); process.exit(1)\n"
FAKE_OK = "console.log(JSON.stringify({action:'allow', degraded:false}))\n"
ROW1 = ('2026-10-19 12:00:00 | 判定层故障 | exit=1 | 故障摘要: s1 | 命令: rm -rf /x | '
        'ts=1000 会话=t18 | 处置=block\n')
ROW2 = ('2026-10-19 12:01:00 | 判定层故障 | exit=127 | 故障摘要: s2 | 命令: ls | '
        'ts=2000 会话=t18 | 处置=pass\n')

# ---- 崩溃检测两态(替代分析器注入) ----
tmp = tempfile.mkdtemp(prefix='hook测试18-用例-')
fake = make_fake(tmp, FAKE_CRASH)

rc, out, fault = run_sh('rm -rf /tmp/x', fake_analyzer=fake)
check('崩溃默认拦截态exit', '2', str(rc))
check('崩溃默认拦截态stderr含故障说明', True, '判定层故障' in out and '命令已拦截' in out)
check('崩溃默认拦截态留痕含故障与处置', True,
      '判定层故障' in fault and 'exit=1' in fault and '处置=block' in fault
      and '命令: rm -rf /tmp/x' in fault)

rc, out, fault = run_sh('rm -rf /tmp/x', fake_analyzer=fake, crash_mode='pass')
check('崩溃pass态exit', '0', str(rc))
check('崩溃pass态无拦截文案', False, '命令已拦截' in out)
check('崩溃pass态留痕处置pass', True, '处置=pass' in fault and '判定层故障' in fault)

fake_err = make_fake(tmp, FAKE_CRASH_ERR)
rc, out, fault = run_sh('ls', fake_analyzer=fake_err)
check('崩溃stderr摘要入留痕', True, 'fake-crash-marker' in fault)
check('崩溃stderr摘要态exit', '2', str(rc))

fake_missing = os.path.join(tmp, 'no-such-analyzer.js')
rc, out, fault = run_sh('ls', fake_analyzer=fake_missing)
check('无node模块形态按故障处置', '2', str(rc))
check('无node模块形态留痕exit=1', True, '判定层故障' in fault and 'exit=' in fault)

fake_ok = make_fake(tmp, FAKE_OK)
rc, out, fault = run_sh('ls', fake_analyzer=fake_ok)
check('正常分析器不受影响exit', '0', str(rc))
check('正常分析器不写故障日志', '', fault)

fake_garbage = make_fake(tmp, "console.log('this is not json garbage')\n")
rc, out, fault = run_sh('ls', fake_analyzer=fake_garbage)
check('非JSON垃圾默认拦截态exit', '2', str(rc))
check('非JSON垃圾留痕含不可解析与处置', True,
      '输出不可解析' in fault and '处置=block' in fault and '输出摘要: this is not json garbage' in fault)
rc, out, fault = run_sh('ls', fake_analyzer=fake_garbage, crash_mode='pass')
check('非JSON垃圾pass态exit', '0', str(rc))
check('非JSON垃圾pass态留痕处置pass', True, '处置=pass' in fault and '输出不可解析' in fault)
shutil.rmtree(tmp, ignore_errors=True)

# ---- crash-notice 提示消费 ----
rc, out, notified = run_notice([ROW1])
check('提示层exit', '0', str(rc))
check('提示层输出含故障提示', True, '判定层故障提示' in out and '1 次' in out)
check('提示层记录已通知ts', '1000', notified)

rc, out, notified = run_notice([ROW1], notified=1000)
check('提示层已通知无新行时无输出', '', out.strip())
check('提示层已通知ts不回退', '1000', notified)

rc, out, notified = run_notice([ROW1, ROW2], notified=500)
check('提示层多条新故障计数', True, '2 次' in out and 'ls' in out)
check('提示层推进ts到最新', '2000', notified)

rc, out, notified = run_notice([], notified=None)
check('提示层无故障日志时无输出', '', out.strip())

total = 24
if fails:
    print('FAIL %d/%d' % (len(fails), total))
    for tag, want, got in fails:
        print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
    sys.exit(1)
print('PASS all %d cases (region 18: 判定层故障处置)' % total)
