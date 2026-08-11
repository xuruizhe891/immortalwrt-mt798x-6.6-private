#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""一次性：从 wire.jsonl 提取 context.append_message 记录（行号/origin/内容前 100 字符）。
用法：python3 20260811-消息提取.py <wire.jsonl路径>"""
import json
import sys

path = sys.argv[1]
for i, line in enumerate(open(path, encoding="utf-8"), 1):
    try:
        obj = json.loads(line)
    except Exception:
        continue
    if obj.get("type") != "context.append_message":
        continue
    msg = obj.get("message", {})
    origin = msg.get("origin", {})
    kind = origin.get("kind", "?")
    name = origin.get("name", "?")
    content = msg.get("content", "")
    if not isinstance(content, str):
        content = json.dumps(content, ensure_ascii=False)
    t = obj.get("time", 0)
    print(f"wire行{i} time={t} origin={kind}/{name} 长度={len(content)}")
    print(f"  前100字符: {content[:100]!r}")
    print()
