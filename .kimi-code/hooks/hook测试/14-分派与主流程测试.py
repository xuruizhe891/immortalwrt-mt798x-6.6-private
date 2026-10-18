#!/usr/bin/env python3
# 区域测试 14:命令分派表与主流程(COMMAND_RULES / DEFAULT_JUDGES / analyze 四阶段编排)
# 断言依据: bash-analyzer.mjs 分派表与主流程当次重读代码(阶段顺序与桶间推送序).
# 纪律: 无风险测试(只喂分析器 stdin); 断言 returncode=0 且 stdout 可解析.
import subprocess, json, sys, os

HOOK_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MJS = os.path.join(HOOK_DIR, 'bash-analyzer.mjs')

CASES = [
    # --- 阶段一先入桶, 与阶段二同桶时按推送序拼接展示 ---
    dict(desc='命令替换与删除同桶按阶段序拼接', cmd='rm $(ls)',
         fields={'action': 'deny', 'region': 14, 'kind': ''},
         label_order=['命令替换 $() 或反引号', '直接删除 rm']),
    # --- 阶段三跨命令多命中按优先级降序 ---
    dict(desc='组合筛选优先于嵌套写入展示', cmd='cat <(ls > /tmp/y) | grep a | grep b | grep c',
         fields={'action': 'discipline', 'region': 13, 'kind': 'filter'},
         label_order=['组合筛选 3 个工具', 'ls 重定向写入']),
    # --- gitlogSeen 只在同管道内生效(跨管道回 300 阈值) ---
    dict(desc='管道内gitlog场景60条放行', cmd='git log | head -60',
         fields={'action': 'allow'}, allow=True),
    dict(desc='跨管道分离后同数字按300阈值拦', cmd='git log | cat; head -60 f',
         fields={'action': 'discipline', 'region': 13,
                 'label': 'head -60 截断', 'kind': 'truncate'}),
    # --- 动态命令名跳过分派(参数里的危险词不判) ---
    dict(desc='动态命令名命中后跳过参数内命令判定', cmd='"$cmd" rm -rf /tmp/x',
         fields={'action': 'deny', 'region': 14, 'label': '内联代码执行 动态命令名'}),
    # --- 查询豁免在分派之前 ---
    dict(desc='顶层查询豁免早于分派', cmd='command -v rm',
         fields={'action': 'allow'}, allow=True),
    # --- DEFAULT 六族经默认分派触达 ---
    dict(desc='未登记命令经默认分派命中提权族', cmd='sudo ls',
         fields={'action': 'refer_user', 'region': 1, 'label': '提权操作 sudo'}),
    dict(desc='未登记普通命令默认分派放行', cmd='ls -la',
         fields={'action': 'allow'}, allow=True),
    # --- 双挂互斥与并存 ---
    dict(desc='dd块设备仅命中存储族', cmd='dd if=/dev/zero of=/dev/sda1',
         fields={'action': 'deny', 'region': 8, 'label': '向块设备写入 dd of=/dev/'}),
    dict(desc='dd普通文件仅命中写入族', cmd='dd if=/dev/zero of=/tmp/f',
         fields={'action': 'discipline', 'region': 11, 'label': 'dd of= 写文件'}),
    # --- 空输入与解析入口 ---
    dict(desc='空输入正常放行', cmd='',
         fields={'action': 'allow', 'degraded': False}),
    # --- hasError 正常判定与补扫同时成立 ---
    dict(desc='畸形树下正常命中与降级标志并存', cmd='echo hi > /tmp/f "unclosed',
         fields={'action': 'discipline', 'region': 11, 'kind': 'write', 'degraded': True}),
]


def run(cmd):
    r = subprocess.run(['node', MJS], input=cmd, capture_output=True, text=True, timeout=20)
    return r.returncode, r.stdout.strip()


def main():
    fails = []
    for c in CASES:
        rc, out = run(c['cmd'])
        tag = c['desc'] + ' | ' + repr(c['cmd'])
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
    print('PASS all %d cases (region 14: 分派与主流程)' % total)


if __name__ == '__main__':
    main()