#!/usr/bin/env python3
# 区域测试 17:外壳状态文件与 Stop 链路(record_veto 写入 / Stop 消费注入 / 窗口与异会话 /
#   损坏行清理 / 多槽 / 旧格式降级)
# 断言依据: 01-bash-guard.sh 当次重读代码(Stop 消费段 155-220 行与 record_veto 234-254 行).
# 纪律: 无风险测试; 同一序列共享状态文件目录模拟跨事件链路; 不执行被测命令.
import subprocess, json, sys, os, tempfile, shutil, time

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SH = os.path.join(HOOK_DIR, '01-bash-guard.sh')


def run_seq(payloads, state_init=None, with_log=True):
    """依次喂多个 payload, 共享同一临时目录(状态文件跨事件存续)."""
    env = dict(os.environ)
    tmp = tempfile.mkdtemp(prefix='hook测试17-')
    state = os.path.join(tmp, 'state.json')
    if state_init is not None:
        with open(state, 'w') as f:
            f.write(state_init)
    env['HOOK_LOG_FILE'] = os.path.join(tmp, '拦截.md')
    env['HOOK_ALLOW_LOG_FILE'] = os.path.join(tmp, '放行.md')
    env['HOOK_STATE_FILE'] = state
    env['HOOK_STATE_DIR'] = tmp
    env['HOOK_BACKUP_DIR'] = '/nonexistent-hook测试备份'
    env['HOOK_MOUNT_POINT'] = '/nonexistent-hook测试挂载点'
    results = []
    for p in payloads:
        r = subprocess.run(['bash', SH], input=p, capture_output=True, text=True,
                           env=env, timeout=30)
        results.append((r.returncode, r.stdout + r.stderr))
    state_after = open(state).read() if os.path.exists(state) else None
    log = open(os.path.join(tmp, '拦截.md')).read() if with_log and os.path.exists(
        os.path.join(tmp, '拦截.md')) else ''
    shutil.rmtree(tmp, ignore_errors=True)
    return results, state_after, log


def pre_payload(command, session='t17'):
    return json.dumps({'hook_event_name': 'PreToolUse', 'tool_name': 'Bash',
                       'session_id': session, 'tool_input': {'command': command}})


def stop_payload(session='t17'):
    return json.dumps({'hook_event_name': 'Stop', 'tool_name': 'Bash',
                       'session_id': session, 'tool_input': {'command': ''}})


fails = []
total = 0

# --- 1. 拦截写入状态文件: 七字段齐全 ---
total += 1
res, state_after, _ = run_seq([pre_payload('rm -rf /tmp/x')])
rc, out = res[0]
tag = '拦截写状态文件七字段'
if rc != 2:
    fails.append((tag, 'exit=2', 'exit=%d' % rc))
elif state_after is None:
    fails.append((tag, 'state exists', 'absent'))
else:
    row = json.loads(state_after.strip().split('\n')[0])
    for k in ('session_id', 'action', 'label', 'cmd', 'ts', 'kind', 'text'):
        if k not in row:
            fails.append((tag, 'field %s' % k, 'row=%r' % row))
    if row.get('action') != 'deny' or row.get('text', '').find('rm 删除不可恢复') < 0:
        fails.append((tag, 'deny with text', 'row=%r' % row))

# --- 2. Stop 消费注入并清空状态文件 ---
total += 1
res, state_after, _ = run_seq([pre_payload('rm -rf /tmp/x'), stop_payload()])
rc, out = res[1]
tag = 'Stop消费注入text并清空'
if rc != 2:
    fails.append((tag, 'exit=2', 'exit=%d out=%r' % (rc, out)))
else:
    if 'rm 删除不可恢复' not in out:
        fails.append((tag, 'stderr has text', 'out=%r' % out))
    if state_after is not None and state_after.strip():
        fails.append((tag, 'state cleared', 'state=%r' % state_after))

# --- 3. 窗口外记录静默清理 exit 0 ---
total += 1
expired = json.dumps({'session_id': 't17', 'action': 'deny', 'label': '直接删除 rm',
                      'cmd': 'rm x', 'ts': int(time.time()) - 8000, 'kind': '',
                      'text': '过期文案'})
res, state_after, _ = run_seq([stop_payload()], state_init=expired + '\n')
rc, out = res[0]
tag = '窗口外静默清理'
if rc != 0:
    fails.append((tag, 'exit=0', 'exit=%d out=%r' % (rc, out)))
if '过期文案' in out:
    fails.append((tag, 'no injection', 'out=%r' % out))
if state_after is not None and state_after.strip():
    fails.append((tag, 'state cleared', 'state=%r' % state_after))

# --- 4. 异会话行保留写回 ---
total += 1
other = json.dumps({'session_id': 't99-other', 'action': 'deny', 'label': 'x',
                    'cmd': 'y', 'ts': int(time.time()), 'kind': '', 'text': '他人文案'}) + '\n'
res, state_after, _ = run_seq([stop_payload(session='t17')], state_init=other)
rc, out = res[0]
tag = '异会话行保留'
if rc != 0:
    fails.append((tag, 'exit=0', 'exit=%d out=%r' % (rc, out)))
if state_after is None or 't99-other' not in state_after:
    fails.append((tag, 'other session kept', 'state=%r' % state_after))

# --- 5. 损坏行清理 ---
total += 1
res, state_after, _ = run_seq([stop_payload()], state_init='not-json-line\n')
rc, out = res[0]
tag = '损坏行清理'
if rc != 0:
    fails.append((tag, 'exit=0', 'exit=%d out=%r' % (rc, out)))
if state_after is not None and state_after.strip():
    fails.append((tag, 'state cleared', 'state=%r' % state_after))

# --- 6. 多槽两行同会话全部注入 ---
total += 1
now = int(time.time())
row1 = json.dumps({'session_id': 't17', 'action': 'deny', 'label': '直接删除 rm',
                   'cmd': 'rm a', 'ts': now, 'kind': '', 'text': '第一条文案'})
row2 = json.dumps({'session_id': 't17', 'action': 'discipline', 'label': 'head -5 截断',
                   'cmd': 'head -5 f', 'ts': now, 'kind': 'truncate', 'text': '第二条文案'})
res, state_after, _ = run_seq([stop_payload()], state_init=row1 + '\n' + row2 + '\n')
rc, out = res[0]
tag = '多槽两行全部注入'
if rc != 2:
    fails.append((tag, 'exit=2', 'exit=%d' % rc))
if '第一条文案' not in out or '第二条文案' not in out:
    fails.append((tag, 'both texts injected', 'out=%r' % out))
if state_after is not None and state_after.strip():
    fails.append((tag, 'state cleared', 'state=%r' % state_after))

# --- 7. 旧格式记录无 text 按 label 降级一行 ---
total += 1
legacy = json.dumps({'session_id': 't17', 'action': 'deny', 'label': '直接删除 rm',
                     'cmd': 'rm a', 'ts': now, 'kind': ''}) + '\n'
res, state_after, _ = run_seq([stop_payload()], state_init=legacy)
rc, out = res[0]
tag = '旧格式无text降级'
if rc != 2:
    fails.append((tag, 'exit=2', 'exit=%d' % rc))
if '文案字段缺失' not in out or '直接删除 rm' not in out:
    fails.append((tag, 'legacy fallback line', 'out=%r' % out))

if fails:
    print('FAIL %d/%d' % (len(fails), total))
    for tag, want, got in fails:
        print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
    sys.exit(1)
print('PASS all %d cases (region 17: 外壳状态文件与Stop链路)' % total)