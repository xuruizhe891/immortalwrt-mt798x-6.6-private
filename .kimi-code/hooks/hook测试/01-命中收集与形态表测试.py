#!/usr/bin/env python3
# 区域测试 01:命中收集与形态表(判定层文件头 + TPL + R + 命中收集 + G_ 组 + FORMS + hit + finalDecision)
# 断言依据: bash-analyzer.mjs 该区域当次重读代码, 每条期望值可指回行号推导.
# 纪律: 无风险测试(只喂分析器 stdin, 不执行被测命令); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

# 协议键序(拦截输出, mjs 文件头协议: text 必须末位; allow 只有 action/degraded)
KEYS_BLOCK = ['action', 'region', 'label', 'reason', 'kind', 'degraded', 'text']
KEYS_ALLOW = ['action', 'degraded']

CASES = [
    # --- 协议字段与键序 ---
    dict(desc='拦截输出七字段且text末位', cmd='sudo ls', fields={
        'action': 'refer_user', 'region': 1, 'label': '提权操作 sudo',
        'reason': '超出 AI 授权', 'kind': '', 'degraded': False},
        keys=KEYS_BLOCK, text_in=['AI 会话没有密码', 'sudo ls(提权操作 sudo)']),
    dict(desc='allow只带action与degraded', cmd='ls -la', fields={
        'action': 'allow', 'degraded': False}, keys=KEYS_ALLOW, text_absent=True),
    # --- 四档与 region 对照(FORMS 定义) ---
    dict(desc='deny档rm与destroyWarn文案', cmd='rm -rf /tmp/x', fields={
        'action': 'deny', 'region': 6, 'label': '直接删除 rm', 'reason': '彻底不可逆', 'kind': ''},
        text_in=['rm 删除不可恢复', 'rm -rf /tmp/x(直接删除 rm)']),
    dict(desc='backup_gate档git与gitBackup文案', cmd='git reset --hard HEAD', fields={
        'action': 'backup_gate', 'region': 10, 'label': 'git reset 可逆破坏',
        'reason': '可逆破坏待备份', 'kind': ''},
        text_in=['丢工作区是超级风险', 'bash backup-repo.sh']),
    dict(desc='discipline档截断与evidenceTruncate文案', cmd='head -5 f', fields={
        'action': 'discipline', 'region': 13, 'label': 'head -5 截断',
        'reason': '证据截断', 'kind': 'truncate'},
        text_in=['先 wc -l 看总量', 'head -5 f(head -5 截断)']),
    # --- kind 四值(写/截断/筛选/禁用) ---
    dict(desc='kind取值write', cmd='echo hi | tee /tmp/f', fields={
        'action': 'discipline', 'region': 11, 'kind': 'write', 'label': 'tee 写文件',
        'reason': '写入未用 Edit/Write'}, text_in=['shell 写入的风险']),
    dict(desc='kind取值filter', cmd='grep -v foo f', fields={
        'action': 'discipline', 'region': 13, 'kind': 'filter', 'label': 'grep/rg -v 排除式筛选',
        'reason': '证据筛选'}, text_in=['排除式筛选静默丢行']),
    dict(desc='kind取值disabled', cmd='sed -n 1p f', fields={
        'action': 'discipline', 'region': 13, 'kind': 'disabled', 'label': 'sed 整命令禁用',
        'reason': '证据截断'}, text_in=['sed/awk 的风险面']),
    # --- 组展开继承(G_TRUNC 组 reason 随组为证据截断) ---
    dict(desc='grepMaxCount命中截断reason随组归证据截断', cmd='grep -m 5 foo f', fields={
        'action': 'discipline', 'region': 13, 'kind': 'truncate',
        'label': 'grep/rg -m 匹配数截断', 'reason': '证据截断'}),
    # --- 多命中拼接与归并(kind/region/reason 取归并后首命中: 同优先级保持先中序, 高优先级排前) ---
    dict(desc='同桶两条命中以分号拼接且首命中为先中者', cmd='grep -v foo f | head -5', fields={
        'action': 'discipline', 'kind': 'filter'},
        label_in=['grep/rg -v 排除式筛选', 'head -5 截断'],
        label_order=['grep/rg -v 排除式筛选', 'head -5 截断'], text_lines=2),
    dict(desc='同kind同label重复命中合并为一条', cmd='head -5 f && head -5 g', fields={
        'action': 'discipline', 'label': 'head -5 截断', 'kind': 'truncate'}, text_lines=1),
    dict(desc='组合筛选优先于单工具截断展示且为首命中', cmd='grep a f | grep b f | grep c f | head -5', fields={
        'action': 'discipline', 'kind': 'filter'},
        label_in=['组合筛选 3 个工具', 'head -5 截断'],
        label_order=['组合筛选 3 个工具', 'head -5 截断'], text_lines=2,
        text_first=['多重预设叠加']),
    # --- 桶序裁决(跨桶只取首个非空桶) ---
    dict(desc='提权与删除跨桶命中取refer_user', cmd='sudo rm -rf /tmp/x', fields={
        'action': 'refer_user', 'region': 1, 'label': '提权操作 sudo',
        'reason': '超出 AI 授权'}),
    # --- 降级路径(finalDecision 的 degraded 追加段与无模板语义) ---
    dict(desc='降级命中只有降级警告段无错误点段', cmd='rm -rf /tmp/x', degraded=True, fields={
        'action': 'deny', 'region': 6, 'label': '直接删除(解析降级备用)',
        'degraded': True}, text_in=['本次为解析降级拦截', 'rm -rf /tmp/x'], text_lines=1),
    # degraded 置位语义(2026-10-18 用户裁决 A): 进入降级路径(解析降级分支或 hasError 补扫触发)
    # 即置位, 与表项是否命中无关 -- allow 如实报告"放行基于降级", hasError 拦截必带警告段.
    dict(desc='降级下无表项命中时allow的degraded仍为真', cmd='ls -la', degraded=True, fields={
        'action': 'allow', 'degraded': True}, keys=KEYS_ALLOW, text_absent=True),
    dict(desc='畸形树正常命中且补扫无表项时拦截带降级警告段', cmd='echo hi > /tmp/f "unclosed', fields={
        'action': 'discipline', 'region': 11, 'kind': 'write', 'degraded': True},
        text_in=['shell 写入的风险', '本次为解析降级拦截'], text_lines=2),
    dict(desc='降级裸重定向经谓词表项命中', cmd='> /tmp/z', degraded=True, fields={
        'action': 'deny', 'region': 12, 'label': '裸重定向清空(解析降级备用)',
        'degraded': True}, text_lines=1),
]


def run(cmd, degraded):
    env = dict(os.environ)
    if degraded:
        env['ANALYZER_MAX_NODES'] = '1'
    r = subprocess.run(['node', MJS], input=cmd, capture_output=True, text=True, env=env, timeout=20)
    return r.returncode, r.stdout.strip()


def main():
    fails = []
    for c in CASES:
        rc, out = run(c['cmd'], c.get('degraded', False))
        tag = c['desc'] + ' | ' + c['cmd']
        if rc != 0:
            fails.append((tag, 'returncode=%d stderr-empty-ok stdout=%r' % (rc, out), ''))
            continue
        try:
            o = json.loads(out)
        except Exception:
            fails.append((tag, 'stdout not json', out))
            continue
        if not isinstance(o, dict) or 'action' not in o:
            fails.append((tag, 'missing action', out))
            continue
        # 键序断言(JSON 文本序 = 对象插入序)
        actual_keys = list(o.keys())
        if 'keys' in c and actual_keys != c['keys']:
            fails.append((tag, 'keys=%s' % c['keys'], 'keys=%s' % actual_keys))
        # 字段子集断言
        for k, v in c.get('fields', {}).items():
            if o.get(k) != v:
                fails.append((tag, '%s=%r' % (k, v), '%s=%r' % (k, o.get(k))))
        # text 有无
        if c.get('text_absent') and 'text' in o:
            fails.append((tag, 'no text key', 'text=%r' % o.get('text')))
        text = o.get('text', '')
        # text 包含子串
        for s in c.get('text_in', []):
            if s not in text:
                fails.append((tag, 'text contains %r' % s, 'text=%r' % text))
        # label 包含与顺序
        label = o.get('label', '')
        for s in c.get('label_in', []):
            if s not in label:
                fails.append((tag, 'label contains %r' % s, 'label=%r' % label))
        order = c.get('label_order')
        if order and not all(label.index(order[i]) < label.index(order[i + 1]) for i in range(len(order) - 1)):
            fails.append((tag, 'label order %s' % order, 'label=%r' % label))
        # text 段数(段间一个换行)
        if 'text_lines' in c and text.count('\n') + 1 != c['text_lines']:
            fails.append((tag, 'text lines=%d' % c['text_lines'], 'lines=%d text=%r' % (text.count('\n') + 1, text)))
        # text 首段包含
        first = text.split('\n')[0] if text else ''
        for s in c.get('text_first', []):
            if s not in first:
                fails.append((tag, 'first seg contains %r' % s, 'first=%r' % first))
    total = len(CASES)
    if fails:
        print('FAIL %d/%d' % (len(fails), total))
        for tag, want, got in fails:
            print('--- %s\n  want: %s\n  got : %s' % (tag, want, got))
        sys.exit(1)
    print('PASS all %d cases (region 01: 命中收集与形态表)' % total)


if __name__ == '__main__':
    main()