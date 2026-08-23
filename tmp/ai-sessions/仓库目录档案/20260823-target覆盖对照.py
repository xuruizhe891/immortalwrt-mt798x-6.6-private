#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
20260823-target覆盖对照.py
用途：对照 agent-15 的 target 探索产出与 target/ 实际目录结构，
      找出探索登记遗漏了哪些目录（主会话验收基准工具）。
输入：target/ 目录树（os.walk 实测）
      tmp/ai-sessions/20260823-target目录探索记录.md（产出文本）
输出：tmp/ai-sessions/20260823-target探索覆盖对照.txt
判定口径（2026-08-23 用户批准）：
  - 目录粒度，不展开到文件粒度（patches-6.6 等大目录不淹没信号）
  - 双判定：完整相对路径命中标 [全]；仅末级目录名命中标 [名]（误计
    风险由主会话阅读时人工剔除）；都不命中标 [无]（遗失候选）
"""
import os

ROOT = "target"
REPORT = "tmp/ai-sessions/20260823-target目录探索记录.md"
OUT = "tmp/ai-sessions/20260823-target探索覆盖对照.txt"

text = open(REPORT, encoding="utf-8").read()

rows = []
for dirpath, dirnames, filenames in os.walk(ROOT):
    dirnames.sort()
    depth = dirpath.count(os.sep) - ROOT.count(os.sep)
    base = os.path.basename(dirpath)
    hit_full = dirpath in text
    hit_base = (base in text) if base else False
    rows.append((dirpath, depth, len(filenames), hit_full, hit_base))

rows.sort()

lines = []
n_total = len(rows)
n_full = sum(1 for r in rows if r[3])
n_base_only = sum(1 for r in rows if not r[3] and r[4])
missed = [(r[0], r[2]) for r in rows if not r[3] and not r[4]]

for rel, depth, n_files, hit_full, hit_base in rows:
    mark = "全" if hit_full else ("名" if hit_base else "无")
    indent = "  " * depth
    lines.append(f"{indent}{os.path.basename(rel)}/  [{n_files} 文件]  提及:{mark}")

lines.append("")
lines.append(f"目录总数: {n_total}")
lines.append(f"完整路径命中: {n_full}")
lines.append(f"仅末级名命中（需人工复核）: {n_base_only}")
lines.append(f"未提及（遗失候选）: {len(missed)}")
lines.append("")
lines.append("===== 未提及目录清单（遗失候选） =====")
for rel, n_files in missed:
    lines.append(f"{rel}  [{n_files} 文件]")

with open(OUT, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

print(f"目录总数 {n_total}，完整路径命中 {n_full}，仅名命中 {n_base_only}，未提及 {len(missed)}")
print(f"对照表已写入 {OUT}（{len(lines)} 行）")
