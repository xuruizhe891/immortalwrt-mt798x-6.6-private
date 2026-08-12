#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""wire.jsonl 思考程度与操作序列统计（2026-08-10，主会话编写）
统计维度：
1. 思考条目：条数、总字符、平均、中位、分布区间
2. 操作序列：每个工具调用的 name+args 前 200 字符（按顺序）
3. 正文条数、hook 拦截数（命令被拒）、用户消息数
用法：python3 20260810-wire统计.py <wire.jsonl路径>
"""
import json
import sys

path = sys.argv[1]
thinks = []   # (wire行号, 字符数)
cmds = []     # (wire行号, "name: args前200字符")
texts = 0
users = 0
hook_blocks = 0

with open(path, encoding="utf-8") as f:
    for i, line in enumerate(f, 1):
        try:
            obj = json.loads(line)
        except Exception:
            continue
        if obj.get("type") != "context.append_loop_event":
            if obj.get("type") == "turn.prompt" and obj.get("origin", {}).get("kind") == "user":
                users += 1
            continue
        ev = obj.get("event", {})
        et = ev.get("type")
        if et == "tool.call" or ("name" in ev and "args" in ev):
            args = ev.get("args", "")
            if not isinstance(args, str):
                args = json.dumps(args, ensure_ascii=False)
            cmds.append((i, f"{ev.get('name','?')}: {args[:200]}"))
            continue
        if et == "tool.result" or ("result" in ev and "toolCallId" in ev):
            res = ev.get("result", "")
            if not isinstance(res, str):
                res = json.dumps(res, ensure_ascii=False)
            if "拒绝执行" in res or "hook" in res.lower() and "拦截" in res:
                hook_blocks += 1
            continue
        part = ev.get("part", {})
        pt = part.get("type")
        if pt == "think":
            txt = part.get("think", "")
            thinks.append((i, len(txt)))
        elif pt == "text":
            texts += 1

n = len(thinks)
total = sum(c for _, c in thinks)
avg = total / n if n else 0
sorted_c = sorted(c for _, c in thinks)
median = sorted_c[n // 2] if n else 0
buckets = {"0(空)": 0, "1-49": 0, "50-199": 0, "200-499": 0, "500-999": 0, "1000-1999": 0, ">=2000": 0}
for _, c in thinks:
    if c == 0:
        buckets["0(空)"] += 1
    elif c < 50:
        buckets["1-49"] += 1
    elif c < 200:
        buckets["50-199"] += 1
    elif c < 500:
        buckets["200-499"] += 1
    elif c < 1000:
        buckets["500-999"] += 1
    elif c < 2000:
        buckets["1000-1999"] += 1
    else:
        buckets[">=2000"] += 1

print("===== 思考程度统计 =====")
print(f"思考条目总数: {n}")
print(f"总字符数: {total}")
print(f"平均字符/条: {avg:.0f}")
print(f"中位字符/条: {median}")
print(f"最小: {sorted_c[0] if n else 0}  最大: {sorted_c[-1] if n else 0}")
print("分布（字符数区间: 条数, 占比）:")
for k, v in buckets.items():
    pct = v / n * 100 if n else 0
    print(f"  {k}: {v} 条 ({pct:.1f}%)")
print()
print(f"正文条数: {texts}  命令条数: {len(cmds)}  用户消息数: {users}  疑似hook拦截结果数: {hook_blocks}")
print()
print("===== 最短的 20 条思考（wire行号: 字符数） =====")
for i, c in sorted(thinks, key=lambda x: x[1])[:20]:
    print(f"  wire行{i}: {c} 字符")
print()
print("===== 操作序列（每条前 200 字符） =====")
for i, c in cmds:
    print(f"[{i}] {c}")
