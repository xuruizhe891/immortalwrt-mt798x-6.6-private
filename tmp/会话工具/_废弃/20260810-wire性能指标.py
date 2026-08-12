#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""wire.jsonl 模型性能指标统计（2026-08-10，主会话编写）
目的：用 deepseek-v4-flash 的实际 TTFT/吞吐，校准"多少秒思考算不合格"的基准。
数据：step.end 的 usage.output、llmFirstTokenLatencyMs、llmStreamDurationMs。
另统计：空思考条目的伴随事件类型（验证"工具调用后空思考是 API 消息细化正常产物"）。
用法：python3 20260810-wire性能指标.py <wire.jsonl路径>
"""
import json
import sys

path = sys.argv[1]
ttfts = []
speeds = []       # (wire行, out_tok, stream_s, tok/s)
streams = []      # (wire行, 流式时长s, out_tok)
outs = []
empty_think_context = []  # 空思考(wire行) 的相邻命令名

lines = open(path, encoding="utf-8").readlines()
records = []
for i, line in enumerate(lines, 1):
    try:
        records.append((i, json.loads(line)))
    except Exception:
        continue

for idx, (i, obj) in enumerate(records):
    if obj.get("type") != "context.append_loop_event":
        continue
    ev = obj.get("event", {})
    et = ev.get("type")
    if et == "step.end":
        u = ev.get("usage", {})
        out = u.get("output", 0)
        ttft = ev.get("llmFirstTokenLatencyMs")
        stream = ev.get("llmStreamDurationMs")
        if ttft:
            ttfts.append(ttft)
        if out:
            outs.append(out)
        if stream and stream > 0:
            streams.append((i, stream / 1000.0, out))
        if out and stream and stream > 0:
            speeds.append((i, out, stream / 1000.0, out / (stream / 1000.0)))
    part = ev.get("part", {})
    if part.get("type") == "think" and not part.get("think", ""):
        # 空思考：找同一 step 内相邻的命令名
        ctx = []
        for j in range(idx + 1, min(idx + 6, len(records))):
            _, nxt = records[j]
            if nxt.get("type") != "context.append_loop_event":
                continue
            nev = nxt.get("event", {})
            if "name" in nev and "args" in nev:
                ctx.append(nev.get("name"))
                break
            npt = nev.get("part", {})
            if npt.get("type") == "think":
                break
        empty_think_context.append((i, ctx[0] if ctx else "(无后续命令)"))

def pctile(s, p):
    return s[min(len(s) - 1, int(len(s) * p))] if s else 0

ttfts_s = sorted(ttfts)
print("===== TTFT（首 token 延迟，毫秒） =====")
print(f"n={len(ttfts)}  中位 {pctile(ttfts_s, 0.5)}  P90 {pctile(ttfts_s, 0.9)}  最大 {ttfts_s[-1] if ttfts_s else 0}")

sp = sorted(s[3] for s in speeds)
print()
print("===== 输出速度（token/秒） =====")
print(f"n={len(speeds)}  中位 {pctile(sp, 0.5):.0f}  P10 {pctile(sp, 0.1):.0f}  P90 {pctile(sp, 0.9):.0f}  最大 {sp[-1] if sp else 0:.0f}")

outs_s = sorted(outs)
print()
print("===== 单步输出 token =====")
print(f"n={len(outs)}  中位 {pctile(outs_s, 0.5)}  P90 {pctile(outs_s, 0.9)}  最大 {outs_s[-1] if outs_s else 0}")

st_s = sorted(s[1] for s in streams)
print()
print("===== 流式时长（秒，生成阶段耗时） =====")
print(f"n={len(streams)}  中位 {pctile(st_s, 0.5):.1f}s  P90 {pctile(st_s, 0.9):.1f}s  最大 {st_s[-1] if st_s else 0:.1f}s")
for lo, hi, label in [(0, 2, "<2s"), (2, 5, "2-5s"), (5, 10, "5-10s"), (10, 20, "10-20s"), (20, 60, "20-60s"), (60, 10**9, ">=60s")]:
    n = sum(1 for _, s, _ in streams if lo <= s < hi)
    print(f"  {label}: {n} 条 ({n / len(streams) * 100:.1f}%)" if streams else "")
# TTFT 与流式的占比（一步总时延 ≈ TTFT + 流式）
if ttfts and streams:
    n_pair = min(len(ttfts), len(streams))
    ttft_med = pctile(sorted(ttfts), 0.5) / 1000.0
    st_med = pctile(st_s, 0.5)
    print(f"一步总时延分解（中位）：TTFT {ttft_med:.1f}s + 流式 {st_med:.1f}s ≈ {ttft_med + st_med:.1f}s；TTFT 占比 {ttft_med / (ttft_med + st_med) * 100:.0f}%")

print()
print("===== 基准估算（读 200 行文档约 4000-8000 token 输入） =====")
if sp:
    med = pctile(sp, 0.5)
    print(f"按中位速度 {med:.0f} tok/s：输出 500 字笔记（约 700 tok）需 {700 / med:.1f}s；")
    print(f"即：一段阅读后间隔 <{700 / med:.0f}s 时，不可能写了 500 字笔记——低于此值判打勾")
    print(f"读+思考一段合理下限参考：TTFT 中位 {pctile(ttfts_s, 0.5)}ms + 笔记输出 {700 / med:.1f}s ≈ {pctile(ttfts_s, 0.5) / 1000 + 700 / med:.0f}s")

print()
print("===== 空思考条目的伴随事件（验证工具调用后空思考正常说） =====")
from collections import Counter
c = Counter(name for _, name in empty_think_context)
print(f"空思考总数: {len(empty_think_context)}")
for name, n in c.most_common():
    print(f"  后续命令 {name}: {n} 条")
