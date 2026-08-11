#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""一次性：从 wire.jsonl 提取全部 turn.prompt 记录（行号/时间/origin/前 120 字符）。
用法：python3 20260811-prompt提取.py <wire.jsonl路径>"""
import json
import sys

path = sys.argv[1]
for i, line in enumerate(open(path, encoding="utf-8"), 1):
    try:
        obj = json.loads(line)
    except Exception:
        continue
    if obj.get("type") != "turn.prompt":
        continue
    origin = obj.get("origin", {})
    kind = origin.get("kind", "?")
    name = origin.get("name", "?")
    prompt = obj.get("prompt", "")
    t = obj.get("time", 0)
    print(f"wire行{i} time={t} origin={kind}/{name} 长度={len(prompt)}")
    print(f"  前120字符: {prompt[:120]!r}")
    print()
