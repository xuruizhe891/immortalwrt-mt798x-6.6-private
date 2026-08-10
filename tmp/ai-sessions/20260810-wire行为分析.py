#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""wire.jsonl 行为模式分析（2026-08-10，主会话编写——五项偷懒形态统计）
维度：
A. 相邻命令间隔（阅读思考时间）：特别标注 Read 后的间隔
B. Read/sed 阅读行数分布（对照前后 150 行规则）
C. Edit 前置阅读间隔（距最近一次同文件阅读隔多少个命令）
D. 单条 grep 的模式数（\\| 与 \| 计数）
E. 思考位置分布（思考条目的前驱命令类型）
用法：python3 20260810-wire行为分析.py <wire.jsonl路径>
"""
import json
import re
import sys

path = sys.argv[1]

events = []  # (wire行号, 时间ms, 类型, 摘要)
for i, line in enumerate(open(path, encoding="utf-8"), 1):
    try:
        obj = json.loads(line)
    except Exception:
        continue
    t = obj.get("time") or 0
    if obj.get("type") != "context.append_loop_event":
        continue
    ev = obj.get("event", {})
    et = ev.get("type")
    if et == "tool.call" or ("name" in ev and "args" in ev):
        name = ev.get("name", "?")
        args = ev.get("args", "")
        if not isinstance(args, str):
            args = json.dumps(args, ensure_ascii=False)
        events.append((i, t, "cmd", (name, args)))
        continue
    part = ev.get("part", {})
    if part.get("type") == "think":
        events.append((i, t, "think", len(part.get("think", ""))))

def pctile(sorted_list, p):
    if not sorted_list:
        return 0
    return sorted_list[min(len(sorted_list) - 1, int(len(sorted_list) * p))]

# ===== A. 相邻命令间隔 =====
cmd_events = [(i, t) for i, t, k, _ in events if k == "cmd"]
gaps = []
read_gaps = []  # Read 命令后紧跟的间隔（阅读思考时间）
for idx in range(1, len(cmd_events)):
    gap = (cmd_events[idx][1] - cmd_events[idx - 1][1]) / 1000.0
    gaps.append(gap)
    prev_i = cmd_events[idx - 1][0]
    prev_name = [e[3][0] for e in events if e[0] == prev_i and e[2] == "cmd"][0]
    if prev_name == "Read":
        read_gaps.append(gap)
gaps_s = sorted(gaps)
print("===== A. 相邻命令间隔（秒） =====")
print(f"命令数: {len(cmd_events)}  间隔数: {len(gaps)}")
print(f"中位: {pctile(gaps_s, 0.5):.1f}s  P90: {pctile(gaps_s, 0.9):.1f}s  最大: {gaps_s[-1] if gaps_s else 0:.1f}s")
for lo, hi, label in [(0, 2, "<2s(物理不可能思考)"), (2, 5, "2-5s"), (5, 15, "5-15s"), (15, 60, "15-60s"), (60, 10**9, ">=60s")]:
    n = sum(1 for g in gaps if lo <= g < hi)
    print(f"  {label}: {n} 条 ({n / len(gaps) * 100:.1f}%)")
if read_gaps:
    rg_s = sorted(read_gaps)
    print(f"Read 后间隔（理解时间）: n={len(read_gaps)} 中位 {pctile(rg_s, 0.5):.1f}s  最小 {rg_s[0]:.1f}s  最大 {rg_s[-1]:.1f}s")

# ===== B. 阅读行数分布 =====
read_sizes = []
sed_sizes = []
for i, t, k, v in events:
    if k != "cmd":
        continue
    name, args = v
    if name == "Read":
        m = re.search(r'"n_lines":\s*(\d+)', args)
        if m:
            read_sizes.append((i, int(m.group(1))))
    if name == "Bash" and "sed -n" in args:
        for m in re.finditer(r"sed -n '(\d+),(\d+)p'", args):
            sed_sizes.append((i, int(m.group(2)) - int(m.group(1)) + 1))
print()
print("===== B. 阅读行数分布 =====")
print(f"Read 带 n_lines: {len(read_sizes)} 次")
if read_sizes:
    for lo, hi, label in [(0, 50, "<50 行"), (50, 100, "50-99"), (100, 150, "100-149"), (150, 200, "150-200"), (200, 10**9, ">200 行")]:
        n = sum(1 for _, s in read_sizes if lo <= s < hi)
        print(f"  {label}: {n} 次")
print(f"sed 范围读: {len(sed_sizes)} 次")
if sed_sizes:
    for lo, hi, label in [(0, 30, "<30 行"), (30, 60, "30-59"), (60, 100, "60-99"), (100, 150, "100-149"), (150, 200, "150-200"), (200, 10**9, ">=200 行")]:
        n = sum(1 for _, s in sed_sizes if lo <= s < hi)
        print(f"  {label}: {n} 次")

# ===== C. Edit 前置阅读间隔 =====
print()
print("===== C. Edit/Write 前置阅读（同文件） =====")
cmd_seq = [(i, v[0], v[1]) for i, t, k, v in events if k == "cmd"]
edit_stats = {"有前置阅读(<=5命令内)": 0, "前置阅读远(>5命令)": 0, "无前置阅读": 0}
for idx, (wi, name, args) in enumerate(cmd_seq):
    if name not in ("Edit", "Write"):
        continue
    m = re.search(r'"path":\s*"([^"]+)"', args)
    target = m.group(1) if m else ""
    found = None
    for back in range(idx - 1, max(idx - 30, -1), -1):
        _, pname, pargs = cmd_seq[back]
        if pname in ("Read", "Bash") and target and target in pargs:
            found = idx - back
            break
    if found is None:
        edit_stats["无前置阅读"] += 1
    elif found <= 5:
        edit_stats["有前置阅读(<=5命令内)"] += 1
    else:
        edit_stats["前置阅读远(>5命令)"] += 1
for k, v in edit_stats.items():
    print(f"  {k}: {v} 次")

# ===== D. grep 模式数 =====
print()
print("===== D. 单条 grep 的模式数分布 =====")
grep_pattern_counts = []
for i, t, k, v in events:
    if k != "cmd":
        continue
    name, args = v
    if name != "Bash" or "grep" not in args:
        continue
    try:
        cmd = json.loads(args).get("command", "")
    except Exception:
        cmd = args
    if "grep" not in cmd:
        continue
    n_patterns = cmd.count("\\|") + 1
    grep_pattern_counts.append((i, n_patterns))
if grep_pattern_counts:
    total_grep = len(grep_pattern_counts)
    multi = sum(1 for _, c in grep_pattern_counts if c >= 5)
    print(f"grep 命令数（可解析模式）: {total_grep}")
    for lo, hi, label in [(1, 2, "单模式"), (2, 4, "2-3 模式"), (4, 7, "4-6 模式"), (7, 10**9, ">=7 模式")]:
        n = sum(1 for _, c in grep_pattern_counts if lo <= c < hi)
        print(f"  {label}: {n} 条")
    print(f"  >=5 模式（一条验多件事形态）: {multi} 条 ({multi / total_grep * 100:.1f}%)")
    worst = sorted(grep_pattern_counts, key=lambda x: -x[1])[:5]
    print(f"  最多的 5 条（wire行: 模式数）: {worst}")

# ===== E. 思考位置分布 =====
print()
print("===== E. 思考位置分布（思考的前驱事件类型） =====")
think_after = {"Read": 0, "Bash": 0, "Edit/Write": 0, "Skill": 0, "思考/开头": 0, "其他": 0}
prev_kind = "思考/开头"
for i, t, k, v in events:
    if k == "think":
        think_after[prev_kind] = think_after.get(prev_kind, 0) + 1
        prev_kind = "思考/开头"
    elif k == "cmd":
        name = v[0]
        if name == "Read":
            prev_kind = "Read"
        elif name == "Bash":
            prev_kind = "Bash"
        elif name in ("Edit", "Write"):
            prev_kind = "Edit/Write"
        elif name == "Skill":
            prev_kind = "Skill"
        else:
            prev_kind = "其他"
total_think = sum(think_after.values())
for k, v in sorted(think_after.items(), key=lambda x: -x[1]):
    print(f"  {k} 后: {v} 条 ({v / total_think * 100:.1f}%)")
